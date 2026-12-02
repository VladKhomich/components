-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local read_threads = require("read_threads")
local codec = require("codec")
local types = require("types")
local json = require("json")
local consts = require("consts")
local failure = require("failure")
local M = {}

local function field(v: unknown, name: string): unknown
    if type(v) ~= "table" then return nil end
    return (v :: { [string]: unknown })[name]
end

-- catch_up waits for the target sequence, defaulting to the head sampled by Core.
function M.catch_up(c: types.ThreadClient, thread_id: string, kind: string, deadline: types.Deadline, max_ticks: integer, target_seq: integer?): (types.CatchUp?, error?)
    local result, err = c:catch_up_projection({ thread_id = thread_id, kind = kind, max_ticks = max_ticks, deadline = deadline.at, target_seq = target_seq })
    if err then return nil, errors.wrap(err, "projection catch-up failed") end
    local done = field(result, "done") == true
    local last_seq = codec.int(field(result, "last_seq"))
    if done and not last_seq then return nil, errors.new({ details = { code = "row_corrupt" }, kind = errors.INTERNAL, message = "catch-up reported no last_seq" }) end
    return { done = done, last_seq = last_seq }, nil
end

-- mismatch reports whether err is the expect conflict named by reason
-- (head_mismatch or version_mismatch).
function M.mismatch(err: error, reason: string?): boolean
    if err:kind() ~= errors.CONFLICT then return false end
    local details = err:details() or {}
    if reason then return details.reason == reason end
    return details.reason == "head_mismatch" or details.reason == "version_mismatch"
end

-- Every name is already fenced by its Work owner. Never call in a SQL write transaction.
function M.retire(board_id: string, subjects: {string}): error?
    if #subjects == 0 then return nil end
    local client, err = read_threads.open()
    if err or not client then return err end
    local _, rerr = client:retire_subjects({thread_id=board_id, subjects=subjects})
    return rerr
end

local function large_text(value: unknown): boolean
    if type(value) == "string" then return #value > consts.LIMITS.event_text_bytes end
    if type(value) == "table" then
        for key, child in pairs(value :: { [unknown]: unknown }) do
            if large_text(key) or large_text(child) then return true end
        end
    end
    return false
end

function M.check_event(event: types.Event): error?
    local body, err = json.encode(event.body)
    if err or not body then return err end
    if #body > consts.LIMITS.event_body_bytes or (event.body.body and #event.body.body > consts.LIMITS.comment_bytes)
        or large_text(event.body) then
        return failure.invalid("event exceeds its size bound", { code = "event_too_large", event = event.type })
    end
    return nil
end

function M.append(c: types.ThreadClient, board_id: string, writes: { types.Write }): (integer?, error?)
    local list: { { [string]: unknown } } = {}
    local heads: { [string]: integer } = {}
    for _, write in ipairs(writes) do
        for _, event in ipairs(write.events) do
            local err = M.check_event(event)
            if err then return nil, err end
        end
        if write.expect_head ~= nil then heads[write.thread_id or board_id] = write.expect_head end
    end
    local fenced: { [string]: { [string]: unknown } } = {}
    local advances: { [string]: { [string]: integer } } = {}
    local schema_checked: { [string]: boolean } = {}
    for _, write in ipairs(writes) do
        local thread = write.thread_id or board_id
        if heads[thread] ~= nil then
            -- The head fence covers every subject read from this projection position.
            local entry = fenced[thread]
            if not entry then
                entry = { thread_id = thread, events = {} :: { types.Event }, expect = { head = heads[thread] } }
                fenced[thread] = entry
                list[#list + 1] = entry
            end
            local events = entry.events :: { types.Event }
            for _, event in ipairs(write.events) do events[#events + 1] = event end
        else
            local batches: { { events: { types.Event }, subject: string?, version: integer? } } = {}
            if write.guards then
                for _, event in ipairs(write.events) do
                    local batch = batches[#batches]
                    if not batch or batch.subject ~= event.subject then
                        batch = { events = {}, subject = event.subject, version = write.guards[event.subject] }
                        batches[#batches + 1] = batch
                    end
                    batch.events[#batch.events + 1] = event
                end
            else batches = { { events = write.events, subject = write.expect_subject, version = write.expect_version } } end
            advances[thread] = advances[thread] or {}
            local versions = advances[thread]
            for _, batch in ipairs(batches) do
                local expect: { [string]: unknown } = {}
                if batch.subject and batch.version ~= nil then
                    expect.subject, expect.version = batch.subject, batch.version + (versions[batch.subject] or 0)
                    if write.expect_schema_version ~= nil and not schema_checked[thread] and batch.subject == write.expect_subject then
                        -- Named transitions share the snapshot and are newly planned events.
                        -- Keyed attempts stamp fresh delivery identities after checking receipts.
                        expect.also = { subject = "schema", version = write.expect_schema_version }
                        schema_checked[thread] = true
                    end
                end
                for _, event in ipairs(batch.events) do versions[event.subject] = (versions[event.subject] or 0) + 1 end
                list[#list + 1] = { thread_id = thread, events = batch.events, expect = next(expect) and expect or nil }
            end
            if write.expect_schema_version ~= nil and not schema_checked[thread] then
                return nil, errors.new({ kind = errors.INTERNAL, message = "named transition has no item append guard", details = { code = "append_guard_missing" } })
            end
        end
    end
    local out, err = c:append_events({ writes = list })
    if err then return nil, err end
    local appended = (out :: { writes: { { thread_id: string, max_seq: integer } } }).writes
    local top = 0
    for _, write in ipairs(appended) do
        if write.thread_id == board_id and write.max_seq > top then top = write.max_seq end
    end
    return top, nil
end

return M
