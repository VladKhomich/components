-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local identity = require("identity")
local work_types = require("work_types")
local schema_commands = require("schema_commands")
local apply_ops = require("apply_ops")
local views = require("views")
local automations = require("automations")
local component = require("component")
local registry = require("registry")
local identifiers = require("identifiers")
local operation_commands = require("operation_commands")
local operation_status = require("operation_status")
local commands = require("commands")
local values = require("values")
local clock = require("clock")
local writer = require("writer")
local limits = require("limits")
local outcomes = require("outcomes")
local threads = require("threads")
local job_types = require("job_types")
local M = {}
function M.batch(owner: work_types.OperationRow): (boolean?, error?)
    if owner.status == "done" then return true, nil end
    local settings, settings_err = limits.read()
    if settings_err or not settings then return nil, settings_err end
    local plan = owner.data.plan :: commands.StoredPackPlan
    local total = operation_status.pack_steps(owner)
    local through = math.min(owner.processed + settings.pack_steps_per_run, total)
    while owner.processed < through do
        if owner.deadline and clock.passed(owner.deadline, time.now()) then return false, nil end
        local aerr = writer.require_access(owner.board_id, writer.admin_access())
        if aerr then return nil, aerr end
        local step = owner.processed
        local err: error? = nil
        if step == 0 then
            local applied, aerr = schema_commands.apply_schema({ board_id = owner.board_id, declaration = plan.declaration,
                expected_generation = owner.data.expected_generation :: integer, key = "pack/" .. owner.operation_id,
                source = "pack", plugin_configs = plan.plugin_configs, trace_context = owner.data.trace_context, pack = { id = plan.pack, version = plan.version, digest = plan.digest, base = plan.base } } :: work_types.SchemaRequest, plan.prepared, owner.deadline)
            if aerr or not applied then return nil, aerr end
        elseif step <= #plan.views then
            local entry = plan.views[step]
            local id, ierr = identifiers.resource(owner.board_id, "view", entry.id)
            if ierr or not id then return nil, ierr end
            local _, verr = views.install(id, { board_id = owner.board_id, title = entry.title, view = entry.view }, entry.revision)
            err = verr
        elseif step <= #plan.views + #plan.automations then
            local entry = plan.automations[step - #plan.views]
            local id, ierr = identifiers.resource(owner.board_id, "automation", entry.id)
            if ierr or not id then return nil, ierr end
            local existing, eerr = component.query({ component_ids = { id }, include = { meta = true }, limit = 1 })
            if eerr then return nil, eerr :: error end
            if existing and existing[1] then
                if existing[1].impl_id ~= entry.type then
                    return nil, errors.new({ kind = errors.INVALID, message = "automation type change requires replacement", details = { code = "pack_automation_type_changed" } })
                end
                local artifact, read_err = automations.export_artifact(id)
                if not artifact then return nil, read_err :: error? end
                local input = artifact.spec.input
                if type(input) ~= "table" then return nil, errors.new({ kind = errors.INTERNAL, message = "pack automation has no stored declaration", details = { code = "row_corrupt" } }) end
                if not values.equal(input, entry.input) then
                    local _, aerr = automations.reconfigure(id, entry.input, {expected_revision=entry.revision})
                    err = aerr :: error?
                end
            else
                local selected, identity_err = identity.from_row(owner.actor_id, owner.actor_context)
                if not selected then return nil, identity_err :: error? end
                local _, aerr = automations.install_type_selected(entry.type, entry.input, { component_id = id,
                    request_id = "pack/" .. owner.operation_id .. "/" .. entry.id, parent_id = owner.board_id,
                    principal = selected.principal })
                err = aerr :: error?
            end
        elseif step == 1 + #plan.views + #plan.automations then
            for _, id in ipairs(plan.traits) do
                local entry, rerr = registry.get(id)
                if rerr then return nil, rerr end
                if not entry or entry.kind ~= "registry.entry" or entry.meta.type ~= "agent.trait" then
                    return nil, errors.new({ kind = errors.INVALID, message = "pack trait is unavailable", details = { code = "pack_trait_unavailable", trait = id } })
                end
            end
            local _, terr = component.update(owner.board_id, { { type = "PATCH_CONTEXT", payload = { patch = { traits = plan.traits } } } })
            err = terr :: error?
        else
            if #plan.base.starter.items > 0 then
                local applied, aerr = apply_ops.apply({ board_id = owner.board_id, ops = plan.base.starter.items, mode = "atomic",
                    source = "pack", key = "pack/" .. owner.operation_id .. "/starter", trace_context = owner.data.trace_context } :: work_types.ApplyRequest, owner.deadline)
                if aerr or not applied then return nil, aerr end
                if not applied.applied then
                    for _, outcome in ipairs(applied.outcomes) do
                        if outcome.status == "conflict" then
                            local refusal = outcomes.error(outcome.status, outcome.findings, outcome.error)
                            if refusal and threads.mismatch(refusal) then return nil, job_types.error_with_retryable(refusal, true) end
                        end
                    end
                    return nil, errors.new({ kind = errors.INVALID, message = "pack starter items are refused", details = { code = "pack_starter_refused", outcomes = applied.outcomes } })
                end
            end
        end
        if err then return nil, err end
        owner.processed = step + 1
        local uerr = operation_commands.update(owner, owner.processed == total and "done" or "running", nil)
        if uerr then return nil, uerr end
    end
    return owner.processed == total, nil
end
return M
