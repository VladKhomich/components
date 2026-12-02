-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local work_types = require("work_types")
local planner = require("planner")
local receipts = require("receipts")
local operation_commands = require("operation_commands")
local failure = require("failure")
local writer = require("writer")
local funcs = require("funcs")
local jobs = require("jobs")
local operations = require("operations")
local plugin_lifecycle = require("plugin_lifecycle")
local M = {}
function M.apply(request: work_types.PackRequest): (work_types.PackResult?, error?)
    local aerr = writer.require_access(request.board_id, writer.admin_access())
    if aerr then return nil, aerr end
    if not request.key or request.key == "" then return nil, failure.invalid("pack key is required") end
    local reconcile_err = plugin_lifecycle.reconcile(request.board_id)
    if reconcile_err then return nil, reconcile_err end
    local hashed = receipts.request_hash({ board_id = request.board_id, pack = request.pack, version = request.version,
        expected_generation = request.expected_generation, starter = request.starter, maps = request.maps,
        resolutions = request.resolutions, declaration = request.declaration, plugin_configs = request.plugin_configs })
    local owner, oerr = operation_commands.get(request.board_id, nil, "pack", request.key)
    if oerr then return nil, oerr end
    local replayed = owner ~= nil
    if owner and owner.request_hash ~= hashed then return nil, receipts.conflict_of() end
    if not owner then
        local execution, perr = planner.plan(request)
        if perr or not execution then return nil, perr end
        local plan = execution.plan
        local known: { [string]: boolean } = {}
        local unresolved: { string } = {}
        for _, conflict in ipairs(plan.conflicts) do
            known[conflict.path] = true
            if not (request.resolutions or {})[conflict.path] then unresolved[#unresolved + 1] = conflict.path end
        end
        for path, choice in pairs(request.resolutions or {}) do
            if not known[path] or (choice ~= "local" and choice ~= "incoming") then
                return nil, failure.invalid("pack resolution names a conflict and selects local or incoming", { code = "invalid_pack_resolution" })
            end
        end
        if #unresolved > 0 then return nil, errors.new({ kind = errors.CONFLICT, message = "pack conflicts require explicit resolutions", details = { code = "pack_conflicts", conflicts = unresolved } }) end
        if #plan.refused > 0 then return nil, failure.invalid("pack changes require migration", { code = "migration_required", changes = plan.refused :: { work_types.Row }, migration = plan.migration }) end
        local starter = plan.initial and (request.starter == true or (request.starter == nil and plan.base.starter.default))
        local stored: work_types.Row = { prepared = execution.prepared, plugin_configs = execution.plugin_configs }
        for field, value in pairs(plan :: work_types.Row) do stored[field] = value end
        owner, oerr = operation_commands.create(request.board_id, "pack", request.key, hashed, { plan = stored, starter = starter,
            expected_generation = request.expected_generation, trace_context = request.trace_context }, true)
        if oerr or not owner then return nil, oerr end
    end
    if owner.actor_id ~= writer.actor_id() then return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "pack installation belongs to its installing admin", details = { code = "operation_identity_mismatch" } }) end
    if owner.status ~= "done" then
        local _, err = funcs.call("kickside.work.jobs:operation_batch", { board_id = request.board_id, operation_id = owner.operation_id })
        local _, werr = jobs.wake_job(owner.job_id, { control = true, ensure_due = true })
        if werr then return nil, werr end
        if err then return nil, err end
    end
    local current, rerr = operation_commands.get(request.board_id, owner.operation_id, nil, nil)
    if rerr or not current then return nil, rerr end
    local plan = current.data.plan :: operations.StoredPackPlan
    return { operation_id = current.operation_id, job_id = current.job_id, status = current.status, generation = plan.generation, replayed = replayed or nil }, nil
end
return M
