-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local security = require("security")
local time = require("time")
local types = require("types")
local work = require("work")

local function run(input: types.ThreadRequest): (unknown, error?)
    local definition, err = contract.get("kickside.core:threads")
    if err or not definition then return nil, err end
    local opened, open_err = definition:with_actor(security.actor()):with_scope(security.scope()):open()
    if open_err or not opened then return nil, open_err end
    local threads = opened :: work.ThreadClient
    local id, event, record = input.attachment, input.event, input.record
    if input.boundary then
        local boundary, err = threads:prune_boundary({ thread_id = id })
        return boundary and boundary.max_pruned_seq, err
    end
    local _, ensure_err = threads:ensure_thread({ component_id = id, impl_id = "kickside.work.templates:attachment" })
    if ensure_err then return nil, ensure_err end
    if not event or not record then
        return nil, errors.new({ kind = errors.INVALID, message = "catalog event is required", details = { code = "template_fact_missing" } })
    end
    local body = { template_id = record.template_id, version = record.version, schema_generation = record.schema_generation }
    local appended, append_err = threads:append_events({ writes = { { thread_id = id, events = { {
        type = event, body = body, external = { external_source = event, external_id = record.version },
    } } } } })
    if append_err or not appended then return nil, append_err end
    local caught, catch_err = threads:catch_up_projection({ thread_id = id, kind = "kickside.work.templates:catalog_projection",
        target_seq = appended.max_seq, deadline = time.now():add(5 * time.SECOND):format(time.RFC3339) })
    if catch_err then return nil, catch_err end
    if caught and caught.done then return true, nil end
    return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "Templates catalog projection is pending",
        details = { code = "template_projection_pending" } })
end

return { run = run }
