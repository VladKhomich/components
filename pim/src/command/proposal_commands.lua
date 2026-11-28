-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local capture = require("capture")
local component = require("component")
local consts = require("consts")
local domain_items = require("domain_items")
local failure = require("failure")
local funcs = require("funcs")
local items = require("items")
local logger = require("logger"):named("kickside.pim.command.proposal_commands")
local persist_types = require("persist_types")
local policy = require("policy")
local proposal_repo = require("proposal_repo")
local proposals = require("proposals")
local schema_plan = require("schema_plan")
local types = require("types")
local uuid = require("uuid")
local values = require("values")
local writer = require("writer")
local command_types = require("command_types")

local M = {}
local EV = consts.EVENTS
local invalid = failure.invalid

local function publish_proposal_count(catalog_id: string)
    local result, err = funcs.call("kickside.pim.binding:publish_meta", { thread_id = catalog_id, proposal_only = true })
    if err or type(result) ~= "table" or result.published ~= true then
        logger:warn("catalog proposal count refresh failed", { catalog_id = catalog_id, error = err and tostring(err) or "proposal count was not published" })
    end
end

-- propose validates at the command head and records the proposal for review.
function M.propose(catalog_id: string, request: types.ProposeRequest): (types.ProposeResult?, error?)
    if #request.items == 0 then return nil, invalid("items required") end
    if #request.items > types.LIMITS.items then return nil, invalid("too many items") end
    local access_err = writer.require_access(catalog_id, component.ACCESS.READ)
    if access_err then return nil, access_err end
    local fingerprint = { op = "propose", items = request.items, source = request.source,
        expected_generation = request.expected_generation, origin = request.origin, provenance = request.provenance }
    local bytes = #values.canonical(request)
    local prepared: command_types.Prepared = { refined = {}, links = {} }
    local out, err = writer.run(catalog_id, request.idempotency, fingerprint, request.trace_context,
        function(db: persist_types.Executor, catalog: types.CatalogState, _head: integer, settings: types.Policy, deadline_ns: integer): (types.Plan?, error?)
            local _, source_err = domain_items.authorize_source(catalog, request.source, writer.actor_id())
            if source_err then return nil, source_err end
            local conflict = schema_plan.require_generation(request.expected_generation, catalog.generation)
            if conflict then return nil, conflict end
            local effective = policy.effective(settings, catalog.compiled.policy)
            if bytes > effective.proposal_bytes then return nil, invalid("proposal exceeds configured byte budget", { code = "proposal_budget_exceeded" }) end
            local count, qerr = proposal_repo.count(db, catalog_id, effective.proposal_count)
            if qerr or not count then return nil, qerr end
            if count >= effective.proposal_count then return nil, invalid("catalog proposal quota reached", { code = "proposal_limit" }) end
            local captured, berr = capture.capture(db, catalog, request)
            if berr or not captured then return nil, berr end
            local planned, perr = items.plan(db, catalog, proposals.plan_request(captured, request.source), writer.actor_id(), settings, deadline_ns, prepared, true)
            if perr or not planned then return nil, perr end
            if not planned.ok then return nil, invalid("proposal items are invalid at the catalog head", { outcomes = planned.outcomes :: { types.JsonObject } }) end
            local id = uuid.v7() :: string
            local body: types.ProposalSubmittedBody = { proposal_id = id, generation = catalog.generation, base = captured.base,
                items = captured.items, source = request.source, origin = request.origin, provenance = request.provenance }
            return { result = { proposal_id = id, status = "pending" },
                events = { { type = EV.PROPOSAL_SUBMITTED, subject = "proposals", body = body } } }, nil
        end, nil, request.source)
    if err or not out then return nil, err end
    publish_proposal_count(catalog_id)
    local recorded = out :: types.ProposeResult
    return { proposal_id = recorded.proposal_id, status = recorded.status }, nil
end

local function get_proposal(db: persist_types.Executor, catalog_id: string, id: string): (types.Proposal?, error?)
    local proposal, err = proposal_repo.get(db, catalog_id, id)
    if err then return nil, err end
    if not proposal then return nil, errors.new({ kind = errors.NOT_FOUND, message = "proposal not found", details = { code = "proposal_not_found" } }) end
    return proposal, nil
end

-- decide rebuilds at the new head after contention. Accepted product edits and
-- their decision are one append, so rejection and acceptance cannot both win.
function M.decide(catalog_id: string, request: types.DecideRequest): (types.DecideResult?, error?)
    local action = request.decision
    if action ~= "accept" and action ~= "reject" then return nil, invalid("decision is accept or reject") end
    local access_err = writer.require_access(catalog_id, component.ACCESS.WRITE)
    if access_err then return nil, access_err end
    local id = request.proposal_id
    local prepared: command_types.Prepared = { refined = {}, links = {} }
    local out, err = writer.run(catalog_id, nil, nil, request.trace_context,
        function(db: persist_types.Executor, catalog: types.CatalogState, head: integer, settings: types.Policy, deadline_ns: integer): (types.Plan?, error?)
            local proposal, perr = get_proposal(db, catalog_id, id)
            if perr or not proposal then return nil, perr end
            if proposal.status ~= "pending" and proposal.status ~= "conflict" then
                if action == "reject" and proposal.status ~= "rejected" then return nil, proposals.decided(proposal.status) end
                return { result = proposals.decision(proposal), events = {} }, nil
            end
            local result: types.DecideResult = { proposal_id = id, status = "rejected" }
            local events: { types.Event } = {}
            if action == "accept" then
                local conflict = schema_plan.require_generation(proposal.generation, catalog.generation)
                if conflict then return nil, conflict end
                local planned, aerr = items.plan(db, catalog, proposals.accept_request(proposal), writer.actor_id(), settings, deadline_ns, prepared, true)
                if aerr or not planned then return nil, aerr end
                if planned.ok then events = planned.events end
                local applied: types.ApplyResult = { outcomes = planned.outcomes, applied = planned.ok,
                    seq = #events > 0 and head + #events or nil, as_of = head + #events + 1 }
                result.status, result.result = proposals.settled(applied), applied
                if result.status == "conflict" and proposal.status == "conflict" and proposal.result
                    and values.equal(proposal.result.outcomes, applied.outcomes) then
                    return { result = proposals.decision(proposal), events = {} }, nil
                end
            end
            local body: types.ProposalDecidedBody = { proposal_id = id, decision = action, status = result.status, result = result.result }
            events[#events + 1] = { type = EV.PROPOSAL_DECIDED, subject = "proposals", body = body }
            return { result = result, events = events }, nil
        end)
    if err or not out then return nil, err end
    publish_proposal_count(catalog_id)
    local recorded = out :: types.DecideResult
    return { proposal_id = id, status = recorded.status, result = recorded.result }, nil
end

return M
