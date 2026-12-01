-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local hash = require("hash")
local security = require("security")
local time = require("time")

local KIND = "kickside.work.time:worklogs"
local SIGNALS = {
    ["kickside.work.time.events:worklog.changed"] = true,
    ["kickside.work.time.events:time.over_estimate"] = true,
}

type Event = { type: string, external: { external_source: string, external_id: string } }

type Request = { attachment: string, method: string, subject: string?, version: integer?, target: integer?,
    external_id: string?, events: { Event }? }

local function run(input: Request): (unknown, error?)
    local definition, err = contract.get("kickside.core:threads")
    if err then return nil, err end
    local threads, open_err = definition:with_actor(security.actor()):with_scope(security.scope()):open()
    if open_err or not threads then return nil, open_err end
    local attachment = input.attachment
    if input.method == "find" then
        local found, find_err = threads:find({ thread_id = attachment, subject = input.subject })
        if find_err then return nil, find_err :: error end
        if found then return found, nil end
        return nil, errors.new({ kind = errors.NOT_FOUND, message = "Time's attachment thread is unavailable",
            details = { code = "time_thread_unavailable" } })
    elseif input.method == "ensure" then
        local cursor, cursor_err = threads:get_projection_cursor({ thread_id = attachment, kind = KIND })
        if cursor then return cursor, nil end
        if cursor_err and not errors.is(cursor_err, errors.NOT_FOUND) then return nil, cursor_err :: error end
        return threads:ensure_thread({ component_id = attachment, impl_id = "kickside.work.time:attachment" })
    elseif input.method == "receipt" then
        return threads:find_event_by_external({ thread_id = attachment, event_type = "kickside.work.time.events:worklog.created",
            external_source = "kickside.work.time", external_id = input.external_id })
    elseif input.method == "append" then
        for _, event in ipairs(input.events or {}) do
            if security.can("threads.output.publish", event.type) ~= true then
                return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "Time cannot publish this event",
                    details = { code = "time_event_denied" } })
            end
            if SIGNALS[event.type] then
                local digest, digest_err = hash.sha256(event.external.external_id)
                if digest_err then return nil, digest_err end
                event.external = { external_source = event.external.external_source, external_id = tostring(digest) }
            end
        end
        return threads:append_events({ thread_id = attachment, events = input.events,
            expect = input.subject and { subject = input.subject, version = input.version } or nil })
    elseif input.method == "catch_up" then
        local caught, catch_err = threads:catch_up_projection({ thread_id = attachment, kind = KIND, target_seq = input.target,
            deadline = time.now():add(5 * time.SECOND):format(time.RFC3339) })
        if catch_err then return nil, catch_err :: error end
        if caught and caught.done then return true, nil end
        return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "Time's worklog projection is pending",
            details = { code = "time_projection_pending" } })
    end
    return nil, errors.new({ kind = errors.INVALID, message = "Unknown Time Threads operation",
        details = { code = "time_thread_operation" } })
end

return { run = run }
