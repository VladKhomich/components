-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local security = require("security")

local function run(request: { thread_id: string }): { [string]: unknown }
    local actor = assert(security.actor())
    local definition = assert(contract.get("kickside.core:threads"))
    local threads = assert(definition:with_actor(actor):with_scope(security.scope()):open())
    local receipt, receipt_err = threads:find_event_by_external({
        thread_id = request.thread_id, event_type = "kickside.work.time.events:worklog.created",
        external_source = "kickside.work.time", external_id = "create/probe/absent",
    })
    local caught, catch_err = threads:catch_up_projection({
        thread_id = request.thread_id, kind = "kickside.work.time:worklogs",
    })
    return {
        actor = actor:id(), receipt_error = receipt_err and receipt_err:details().code,
        catch_up_error = catch_err and catch_err:details().code,
        receipt_absent = receipt ~= nil and receipt.event == nil, caught_up = caught ~= nil and caught.done == true,
    }
end

return { run = run }
