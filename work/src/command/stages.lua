-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_repo = require("board_repo")
local hash = require("hash")
local security = require("security")
local funcs = require("funcs")
local values = require("values")
local identifiers = require("identifiers")
local identity = require("identity")
local writable_sink = require("writable_sink")
local database = require("database")
local principals = require("principals")
local prepare = require("prepare")
local report = require("report")
local limits = require("limits")
local receipts = require("receipts")
local failure = require("failure")
local writer = require("writer")
local outcomes = require("outcomes")
local job_types = require("job_types")
local threads = require("threads")
local data_error = require("data_error")
local types = require("types")
local apply_ops = require("apply_ops")
local component = require("component")
local contract = require("contract")
local domain = require("domain")
local uuid = require("uuid")
local M = {}
function M.token(value: unknown): (types.Token?, error?)
    if type(value) ~= "table" then return nil, failure.invalid("Work completion requires a stage token") end
    local token = value :: types.Token
    for key in pairs(token) do
        if key ~= "board_id" and key ~= "item" and key ~= "visit" and key ~= "attempt" then
            return nil, failure.invalid("unknown Work token field", { code = "stage_token_invalid" })
        end
    end
    if type(token.board_id) ~= "string" or not uuid.validate(token.board_id)
        or type(token.item) ~= "string" or not uuid.validate(token.item)
        or type(token.visit) ~= "number" or token.visit < 1 or token.visit % 1 ~= 0
        or type(token.attempt) ~= "number" or token.attempt < 1 or token.attempt % 1 ~= 0 then
        return nil, failure.invalid("Work token requires board/item UUIDs and positive integer visit/attempt", { code = "stage_token_invalid" })
    end
    return token, nil
end

function M.completion_principal(input: { board_id: string, actor_id: string }): (boolean?, error?)
    local context, cerr = component.get_context(input.board_id, component.ACCESS.ADMIN)
    if cerr then return nil, cerr :: error end
    local stored = context and context[identity.CONTEXT_KEY]
    local valid, ierr = identity.validate(stored)
    if not valid then return nil, ierr :: error? end
    if input.actor_id ~= identity.actor_key(stored.principal) then
        return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "completion requires the stored board principal", details = { code = "stage_launch_principal_denied" } })
    end
    return true, nil
end

function M.finish(token: types.Token, outcome: string, run_id: string?, rejection: boolean?): (types.WorkflowResult?, error?)
    local denied = writer.require_access(token.board_id, writer.write_access())
    if denied then return nil, denied end
    local admitted, principal_err = funcs.call("kickside.work.command:stage_completion_principal",
        { board_id = token.board_id, actor_id = writer.actor_id() })
    if principal_err or admitted ~= true then return nil, principal_err end
    local result, err = apply_ops.apply({ board_id = token.board_id, source = rejection and "flow_launch_rejected" or "flow_completion",
        trace_context = run_id and { trace_id = "workflow:" .. run_id, run_id = run_id } or nil,
        ops = { { op = "report", completion = true, item = token.item, visit = token.visit, attempt = token.attempt,
            outcome = outcome, outputs = rejection and { error = "flow_launch_rejected" } or nil } } })
    if err then
        if err:kind() == errors.CONFLICT and (err:details() or {}).code == "head_changed" then
            return nil, job_types.error_with_retryable(err, true)
        end
        return nil, err
    end
    if not result then return nil, nil end
    local one = result.outcomes[1]
    local refusal = outcomes.error(one.status, one.findings, one.error)
    if refusal and threads.mismatch(refusal) then return nil, job_types.error_with_retryable(refusal, true) end
    if refusal then return nil, refusal end
    return { success = true, result = one.status == "applied" and "updated" or "noop" }, nil
end

local function pending(message: string): types.WorkflowResult
    return { success = false, error = { code = "provider_unavailable", message = message, retriable = true, scope = "flow", retry_after_ms = 2000 } }
end
local function launcher_denied(): types.WorkflowResult
    return data_error.failure(errors.new({ kind = errors.PERMISSION_DENIED, message = "stage delivery requires the owned launcher",
        details = { code = "stage_launcher_mismatch" } })) :: types.WorkflowResult
end
function M.launch(req: types.LaunchRequest): types.WorkflowResult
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
    local owned, ownership_err = funcs.call("kickside.work.command:stage_launcher",
        { board_id = board_id, id = launcher, execution = execution })
    if ownership_err and not errors.is(ownership_err, errors.CONFLICT) then return data_error.failure(ownership_err) :: types.WorkflowResult end
    if owned ~= true then return launcher_denied() end
    local deadline, deadline_err = limits.deadline("command_deadline_ms")
    if not deadline then return data_error.failure(deadline_err :: error) :: types.WorkflowResult end
    local covered, cover_err = receipts.covered(board_id, deadline)
    if cover_err then
        -- A paused cursor can catch up after it resumes.
        if cover_err:kind() == errors.CONFLICT then cover_err = job_types.error_with_retryable(cover_err, true) end
        return data_error.failure(cover_err) :: types.WorkflowResult
    end
    if not covered then return pending("the board projection returned no position") end
    local entry = req.input or {}
    if entry.board_id ~= nil and entry.board_id ~= board_id then
        return data_error.failure(failure.invalid("stage entry targets another board")) :: types.WorkflowResult
    end
    local token, terr = M.token({ board_id = board_id, item = entry.item, visit = entry.visit, attempt = entry.attempt })
    if terr or not token then return data_error.failure(terr :: error) :: types.WorkflowResult end
    local refusal: domain.OpPlan?
    local target, read_err = database.with_db(function(db, dialect): (types.ProcessTarget?, error?)
        local board, err = board_repo.get(db, board_id)
        if not board then return nil, err end
        local principal_err = principals.resolve(board)
        if principal_err then return nil, principal_err end
        local current
        current, refusal = report.current(prepare.context(db, board, writer.actor_id(), writer.stamp_now(), dialect),
            { op = "report", item = token.item, visit = token.visit, attempt = token.attempt })
        return current, nil
    end)
    if read_err then return data_error.failure(read_err) :: types.WorkflowResult end
    if not target then
        if refusal and refusal.status ~= "unchanged" then return data_error.failure(outcomes.error(refusal.status, refusal.findings, refusal.error) :: error) :: types.WorkflowResult end
        return { success = true, result = "noop" }
    end
    local delivery = target.item.work and target.item.work.stage_delivery
    if not delivery then return { success = true, result = "noop" } end
    if target.item.life == "trashed" then return pending("stage visit is in trash") end
    local ref = delivery.flow_ref
    local key, kerr = hash.sha256(values.canonical({ board_id, token.item, token.visit, token.attempt }))
    if kerr then return data_error.failure(kerr) :: types.WorkflowResult end
    if not key then return pending("stage admission key is unavailable") end
    local definition, definition_err = contract.get("kickside.data:writable")
    if definition_err or not definition then return data_error.failure(definition_err :: error) :: types.WorkflowResult end
    local sink, open_err = definition:open("kickside.workflows:run")
    if open_err or not sink then return data_error.failure(open_err :: error) :: types.WorkflowResult end
    local written, err = sink:write({ config = { flow_ref = ref,
        completion = { component_id = board_id, token_fields = { "board_id", "item", "visit", "attempt" } } },
        input = { board_id = board_id, item = token.item, state = delivery.state, visit = token.visit, attempt = token.attempt },
        sink_op = "create", origin = origin, automation_ref = automation,
        identity_key = key, idempotency_key = key, trace_context = req.trace_context })
    local result = written :: types.WorkflowResult?
    if err then return data_error.failure(err) :: types.WorkflowResult end
    if not result then return pending("run admission returned no acknowledgement") end
    if result.success or (result.error and result.error.retriable) then return result :: types.WorkflowResult end
    if not result.error or result.error.retriable ~= false then return pending("run admission returned no definite refusal") end
    local closed, cerr = M.finish(token, "failed", nil, true)
    if cerr then return data_error.failure(cerr) :: types.WorkflowResult end
    return closed :: types.WorkflowResult
end
return M
