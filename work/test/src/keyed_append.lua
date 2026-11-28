-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local apply_ack = require("apply_ack_probe")
local receipt = require("receipt_probe")
local schema_guard = require("schema_guard_probe")
local delivery = require("delivery_probe")
local binding = require("binding_probe")
local retention = require("retention_probe")
local retirement = require("retirement_probe")
local reindex = require("reindex_probe")
local move = require("move_probe")
local bulk = require("bulk_fixture")
local pack = require("pack_fixture")
local contract = require("contract")
local sql = require("sql")
local domain = require("domain")

type Write = { thread_id: string, events: {domain.Event}, expect: {version: integer?}? }
local M = {}

local function real(): (domain.ThreadClient?, error?)
    local definition, err = contract.get("kickside.core:threads")
    if err or not definition then return nil, err end
    local client, open_err = definition:open("app:real_threads")
    return client :: domain.ThreadClient?, open_err
end

function M.retire_subjects(input: { thread_id: string, subjects: { string } }): (unknown, error?)
    local client, err = real()
    if err or not client then return nil, err end
    local result, retire_err = client:retire_subjects(input)
    if retire_err then return nil, retire_err end
    local after_err = retirement.after(input.thread_id, input.subjects)
    if after_err then return nil, after_err end
    return result, nil
end

function M.append_events(input: domain.ThreadRequest): (unknown, error?)
    local client, err = real()
    if err or not client then return nil, err end
    local writes = input.writes :: {Write}?
    if not writes then return client:append_events(input) end
    local board_id: string? = nil
    local schema = false
    local bulk_progress: domain.Event? = nil
    local bulk_chunk = false
    local pack_schema = false
    local move_phase: string? = nil
    for _, write in ipairs(writes) do
        local first = write.events[1]
        if first and first.type:match("^kickside%.work%.events:") and not first.type:match(":prefix%.") then
            board_id = board_id or write.thread_id
            for _, event in ipairs(write.events) do
                local key = event.body and event.body.command_key
                if event.type == "kickside.work.events:bulk.progress" then bulk_progress = event end
                if key and key:match("^apply/bulk/") then bulk_chunk = true end
                if event.type == "kickside.work.events:schema.applied" and event.body.source == "pack" then pack_schema = true end
                if event.type == "kickside.work.events:item.move_prepared" or event.type == "kickside.work.events:item.moved_out" then
                    move_phase = event.type
                end
                if event.type == "kickside.work.events:schema.applied" or key and key:match("^schema/") then schema = true end
            end
        end
    end
    if not board_id then return client:append_events(input) end
    if bulk_progress then
        local refused = bulk.before_progress(board_id, bulk_progress)
        if refused then return nil, refused end
        local out, err = client:append_events(input)
        if out and not err then bulk.after_progress(board_id, bulk_progress) end
        return out, err
    end
    if move_phase then
        local refused = move.before_append(board_id, move_phase)
        if refused then return nil, refused end
    end
    local injected = retention.before_append(board_id, writes)
    if injected then return nil, injected end
    if schema then
        if pack_schema then
            local refused = pack.refuse(board_id, "before_schema")
            if refused then return nil, refused end
        end
        local refused = binding.before_append(board_id)
        if refused then return nil, refused end
        return client:append_events(input)
    end
    injected = delivery.before_append(client, board_id, writes)
    if injected then return nil, injected end
    local db = assert(sql.get("app:db"))
    local rows = assert(db:query("SELECT item_id FROM work_keyed_churn WHERE board_id=$1", { board_id }))
    db:release()
    if rows[1] then
        assert(client:append_events({ writes = { { thread_id = board_id, events = {
            { type = "kickside.work.events:item.ranked", subject = "command", body = { item = rows[1].item_id } },
        } } } }))
    end
    local observed = schema_guard.interleave(client, board_id)
    local out, append_err = observed:append_events(input)
    if not append_err and out then
        local top = 0
        for _, result in ipairs((out :: {writes: {{thread_id: string, max_seq: integer}}}).writes) do
            if result.thread_id == board_id then top = math.max(top, result.max_seq) end
        end
        if bulk_chunk then bulk.record_page_seq(board_id, top) end
        apply_ack.after_append(client :: apply_ack.TestThreadClient, board_id, writes, top)
    end
    return out, append_err
end

function M.find(input: domain.ThreadRequest): (unknown, error?)
    local client, err = real()
    if err or not client then return nil, err end
    local out, find_err = client:find(input)
    if not find_err and type(input.subject) == "string" then
        receipt.before_find(input.thread_id :: string, input.subject)
    end
    return out, find_err
end

function M.catch_up_projection(input: domain.ThreadRequest): (unknown, error?)
    local client, err = real()
    if err or not client then return nil, err end
    if input.target_seq == nil then receipt.before_cover(input.thread_id :: string) end
    local covered, covered_err = apply_ack.covered(client, input)
    if covered or covered_err then return covered, covered_err end
    local out, catch_err = client:catch_up_projection(input)
    if catch_err or not out then return out, catch_err end
    if input.target_seq ~= nil then
        local bulk_err = bulk.after_cover(input.thread_id :: string, input.target_seq :: integer)
        if bulk_err then return nil, bulk_err end
        return out, nil
    end
    local wait_err = reindex.wait(input.thread_id :: string)
    if wait_err then return nil, wait_err end
    return out, nil
end

return M
