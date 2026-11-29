-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local schema_repo = require("schema_repo")
local item_index = require("item_index")
-- Point reads and pages share one transition catalogue and batched predicate evaluation.
local storage_types = require("storage_types")
local process = require("process")
local transition_rules = require("transition_rules")
local guards = require("guards")
local seams = require("seams")
local search = require("search")
local conditions = require("conditions")
local predicates = require("predicates")
local flow = require("flow")
local identity = require("identity")
local clock = require("clock")
local security = require("security")
local domain = require("domain")
local types = require("types")
local M = {}
local hooks = { operand = seams.operand, search = search.predicate }

function M.list(tx: storage_types.Executor, board: domain.Board, items: { domain.Item }, dialect: string, writable: boolean): ({ [string]: { domain.TransitionView } }?, error?)
    local out: { [string]: { domain.TransitionView } } = {}
    local definitions: { [string]: { process: domain.Process, model: domain.Model } } = {}
    local groups: { types.TransitionGroup } = {}
    local by_key: { [string]: types.TransitionGroup } = {}
    for _, item in ipairs(items) do
        out[item.item_id] = {}
        if writable and item.life == "live" and board.model.item_types[item.type] then
            local identity = item.type .. ":" .. item.process_generation
            local recorded = definitions[identity]
            if not recorded then
                local definition, err, model = schema_repo.process(tx, board, item)
                if err or not definition or not model then return nil, err end
                recorded = { process = definition, model = model }
                definitions[identity] = recorded
            end
            local definition, model = recorded.process, recorded.model
            local function leaving(active: domain.Item, region: string?): error?
                local state = process.state_of(definition :: domain.Process, active.state) :: domain.State
                for _, t in ipairs(process.people(definition :: domain.Process, active.state)) do
                    if not transition_rules.owner(board.compiled, item.type, definition.id, t) and not process.named_refusal(state, t) then
                        local key = identity .. ":" .. t.id .. ":" .. (region or "")
                        local group = by_key[key]
                        if not group then
                            local where, err = predicates.rebind(t.when, model, board.model)
                            if err then return err end
                            local required: { string } = {}
                            for _, code in ipairs(t.require) do
                                local field = board.model.by_id[model.fields[code].id]
                                required[#required + 1] = field and field.code or code
                            end
                            group = { candidates = {}, items = {}, where = where, require = required, model = model, process = definition }
                            by_key[key] = group
                            groups[#groups + 1] = group
                        end
                        group.items[#group.items + 1] = active
                        group.candidates[#group.candidates + 1] = { item = active, root = item, transition = t, region = region }
                    end
                end
                return nil
            end
            local err = leaving(item, nil)
            if err then return nil, err end
            local state = process.state_of(definition, item.state) :: domain.State
            for _, region in ipairs(state.regions or {}) do
                local err = leaving(process.region(item, region.id, definition), region.id)
                if err then return nil, err end
            end
        end
    end
    local full: { string } = {}
    if #groups > 0 then
        for state, rule in pairs(board.compiled.policy.wip or {}) do
            if rule.hard then
                local exceeds, err = item_index.exceeds_wip(tx, board.board_id, state, rule.limit, 1)
                if err then return nil, err end
                if exceeds then full[#full + 1] = state end
            end
        end
    end
    local caller = security.actor()
    local actor = caller and caller:id()
    local now = #full > 0 and clock.now() or nil
    for _, group in ipairs(groups) do
        local matches: { [string]: boolean }? = nil
        if group.where ~= nil then
            local selected, err = conditions.matching(tx, board, group.items, group.where, actor, dialect, nil, nil, true, hooks)
            if err or not selected then return nil, err end
            matches = selected
        end
        for _, candidate in ipairs(group.candidates) do
            if not matches or matches[candidate.item.item_id] then
                local t = candidate.transition
                local admitted, _, err = guards.evaluate(board, candidate.item, t, t.guards)
                if err then return nil, err end
                if admitted and now then
                    local principal, principal_err = identity.principal_of_key(actor)
                    local function check(item: domain.Item, where: unknown): (boolean, error?)
                        return conditions.check(tx, board, group.model, item, where, actor, dialect, nil, nil, hooks)
                    end
                    local run: domain.Run = { actor = actor :: string, at = now, principal = principal :: domain.PrincipalDecl?,
                        principal_error = principal_err :: error?, check = check, guard = guards.evaluate, budget = { steps = 0, chain = {} } }
                    local projected = flow.copy(candidate.root)
                    local events, _, err = flow.transition(board, projected, t, {}, group.process, group.model, candidate.region, run)
                    if err then return nil, err end
                    -- Transitions that need form values remain discoverable. For a runnable edge,
                    -- use the same settled item as command capacity admission, including regions.
                    if events then
                        for _, state in ipairs(full) do
                            if process.holds_state(projected, state) and not process.holds_state(candidate.root, state) then
                                admitted = false
                                break
                            end
                        end
                    end
                end
                if admitted then
                    local list = out[candidate.item.item_id]
                    list[#list + 1] = { id = t.id, name = t.name, to = t.to, require = group.require, region = candidate.region }
                end
            end
        end
    end
    return out, nil
end
return M
