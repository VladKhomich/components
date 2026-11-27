-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_repo = require("board_repo")
local hash = require("hash")
local security = require("security")
local values = require("values")
local identifiers = require("identifiers")
local identity = require("identity")
local automations = require("automations")
local writable_sink = require("writable_sink")
local workflow_sink = require("workflow_sink")
local completion = require("completion")
local database = require("database")
local principals = require("principals")
local prepare = require("prepare")
local report = require("report")
local limits = require("limits")
local receipts = require("receipts")
local failure = require("failure")
local writer = require("writer")
local outcomes = require("outcomes")
local data_error = require("data_error")
local types = require("types")
local M = {}
local function pending(message: string): types.WorkflowResult
    return { success = false, error = { code = "provider_unavailable", message = message, retriable = true, scope = "flow", retry_after_ms = 2000 } }
end
local function launcher_denied(): types.WorkflowResult
    return data_error.failure(errors.new({ kind = errors.PERMISSION_DENIED, message = "stage delivery requires the owned launcher",
        details = { code = "stage_launcher_mismatch" } })) :: types.WorkflowResult
end
function M.write(req: types.LaunchRequest): types.WorkflowResult
    local origin, origin_err = writable_sink.origin(req)
    if not origin then return origin_err :: types.WorkflowResult end
    local board_id = req.config and req.config.board_id or ""
    local launcher, id_err = identifiers.uuid("kickside.work.launcher.v1\0" .. board_id)
    if id_err or not launcher then return data_error.failure(id_err :: error) :: types.WorkflowResult end
    local actor = security.actor()
    local execution = actor and actor:meta().execution_identity
    local valid = identity.validate(execution)
    local automation = req.automation_ref
    if origin ~= launcher or not actor or not valid or execution.component_id ~= board_id
        or actor:id() ~= identity.actor_key(execution.principal)
        or type(automation) ~= "table" or automation.kind ~= "automation" or automation.id ~= launcher
        or type(automation.revision) ~= "number" or math.tointeger(automation.revision) == nil or automation.revision < 1 then
        return launcher_denied()
    end
    if req.sink_op ~= "upsert" then return data_error.failure(failure.invalid("stage launcher supports upsert")) :: types.WorkflowResult end
    local aerr = writer.require_access(board_id, writer.write_access())
    if aerr then return data_error.failure(aerr) :: types.WorkflowResult end
    local runtime, runtime_err = automations.get_runtime({ id = launcher })
    if runtime_err then return data_error.failure(runtime_err :: error) :: types.WorkflowResult end
    if not runtime or runtime.type ~= "kickside.sync:sync" or not values.equal(execution, runtime.execution_identity) then return launcher_denied() end
    local deadline, deadline_err = limits.deadline("command_deadline_ms")
    if not deadline then return data_error.failure(deadline_err :: error) :: types.WorkflowResult end
    local covered, cover_err = receipts.covered(board_id, deadline)
    if not covered then return pending(tostring(cover_err)) end
    local entry = req.input or {}
    if entry.board_id ~= nil and entry.board_id ~= board_id then
        return data_error.failure(failure.invalid("stage entry targets another board")) :: types.WorkflowResult
    end
    local token, terr = completion.token({ board_id = board_id, item = entry.item, visit = entry.visit, attempt = entry.attempt })
    if terr or not token then return data_error.failure(terr :: error) :: types.WorkflowResult end
    local db, derr = database.open()
    if derr or not db then return data_error.failure(derr :: error) :: types.WorkflowResult end
    local board, berr = board_repo.get(db, board_id)
    if board and not berr then berr = principals.resolve(board) end
    local target: types.ProcessTarget? = nil
    local refusal: domain.OpPlan? = nil
    if board and not berr then
        target, refusal = report.current(prepare.context(db, board, writer.actor_id(), writer.stamp_now(), db:type()),
            { op = "report", item = token.item, visit = token.visit, attempt = token.attempt })
    end
    db:release()
    if berr then return data_error.failure(berr) :: types.WorkflowResult end
    if not target then
        if refusal and refusal.status ~= "unchanged" then return data_error.failure(outcomes.error(refusal.status, refusal.findings, refusal.error) :: error) :: types.WorkflowResult end
        return { success = true, result = "noop" }
    end
    local delivery = target.item.work and target.item.work.stage_delivery
    if not delivery then return { success = true, result = "noop" } end
    if target.item.life == "trashed" then return pending("stage visit is in trash") end
    local ref = delivery.flow_ref
    local key, kerr = hash.sha256(values.canonical({ board_id, token.item, token.visit, token.attempt }))
    if kerr then return pending(tostring(kerr)) end
    local result, err = workflow_sink.write({ config = { flow_ref = ref,
        completion = { component_id = board_id, token_fields = { "board_id", "item", "visit", "attempt" } } },
        input = { board_id = board_id, item = token.item, state = delivery.state, visit = token.visit, attempt = token.attempt },
        sink_op = "create", origin = origin, automation_ref = automation,
        identity_key = tostring(key), idempotency_key = tostring(key), trace_context = req.trace_context })
    if err or not result then return pending(tostring(err or "run admission returned no acknowledgement")) end
    if result.success or (result.error and result.error.retriable) then return result :: types.WorkflowResult end
    if not result.error or result.error.retriable ~= false then return pending("run admission returned no definite refusal") end
    -- An existing reservation can already have reached the engine after an
    -- acknowledgement loss. Its eventual completion owns the outcome.
    local reserved, rerr = workflow_sink.find(ref.id, launcher :: string, tostring(key))
    if rerr or reserved then return pending(tostring(rerr or "reserved run awaits admission/completion")) end
    local closed, cerr = completion.finish(token, "failed", nil, true)
    if cerr then return data_error.failure(cerr) :: types.WorkflowResult end
    return closed :: types.WorkflowResult
end
return M
