-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local component = require("component")
local identifiers = require("identifiers")
local probe = require("probe")
local security = require("security")
local M = {}
local LAUNCHER = "kickside.work.sink:stage_launcher"
function M.run(a)
    if a.op == "resume_work_projection" then
        local threads = assert(assert(contract.get("kickside.core:threads")):open())
        return threads:resume_projection({ thread_id = a.board_id, kind = "kickside.work:board_model" })
    end
    if a.op == "probe" then return probe.set(a.board_id, a.mode) end
    if a.op == "observed" then return probe.read(a.board_id) end
    if a.op == "complete" then
        local target, err = component.open(a.board_id, component.ACCESS.WRITE, "kickside.workflows:run_completion")
        if err or not target then return nil, err end
        return target:complete(a.envelope)
    end
    if a.op == "launch" then
        local sink = assert(assert(contract.get("kickside.data:writable")):open(LAUNCHER))
        return sink:write(a.request)
    end
    if a.op == "deliver" or a.op == "replay_workflow" then
        local launcher = assert(identifiers.uuid("kickside.work.launcher.v1\0" .. a.board_id))
        local actor = assert(security.actor())
        local meta = actor:meta()
        meta.execution_identity = assert(component.get_private_context(launcher))._execution_identity
        local execution = assert(security.new_actor(actor:id(), meta))
        if a.op == "replay_workflow" then
            local sink = assert(assert(contract.get("kickside.data:writable")):with_actor(execution)
                :with_scope(security.scope()):open("app:real_workflow_run"))
            return sink:write(a.request)
        end
        local sink = assert(assert(contract.get("kickside.data:writable")):with_actor(execution)
            :with_scope(security.scope()):open(LAUNCHER))
        return sink:write(a.request)
    end
    if a.op == "teardown" then
        local client=assert(assert(contract.get("kickside.work:board")):open())
        return client:delete({board_id=a.board_id})
    end
    return nil, errors.new({kind=errors.INVALID,message="unknown delivery fixture operation"})
end
function M.crash(_input) return nil,errors.new({kind=errors.INTERNAL,message="delivery fixture crashed before report"}) end
return M
