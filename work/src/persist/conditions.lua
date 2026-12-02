-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local alias_repo = require("alias_repo")
local domain = require("domain")
local item_index = require("item_index")
local predicates = require("predicates")
local query_sql = require("query_sql")
local rules = require("rules")
local storage_types = require("storage_types")
local generated = require("generated")

local M = {}

function M.resolver(tx: storage_types.Executor, board: domain.Board, bound: boolean?): domain.Resolver
    return predicates.targets(board.compiled, function(raw: unknown): (unknown, error?)
        if type(raw) ~= "string" then return {} end
        local item, err = alias_repo.resolve_key(tx, raw)
        if err then return nil, err end
        return item and item.board_id == board.board_id and item.number or -1
    end, board.memberships, bound)
end

function M.compile(tx: storage_types.Executor, board: domain.Board, where: unknown, actor: string?, dialect: string): (domain.Condition?, error?)
    local node, err = predicates.compile(board.compiled, board.board_id, actor, where, M.resolver(tx, board))
    if err or not node then return nil, err end
    return query_sql.render(node, { names = generated.names(board.board_id), dialect = dialect, board_id = board.board_id })
end

function M.matching(tx: storage_types.Executor, board: domain.Board, items: { domain.Item }, where: unknown, actor: string?, dialect: string, working: storage_types.WorkingState?, deny_unreadable: boolean?, bound: boolean?, hooks: domain.PredicateHooks): ({ [string]: boolean }?, error?)
    if #items == 0 then return {}, nil end
    local used: { [string]: boolean } = {}
    local _, ierr = predicates.inspect(where, used, 1)
    if ierr then return nil, ierr end
    local base = M.resolver(tx, board, bound)
    local eligible: { string } = {}
    local related = predicates.related(where)
    for _, item in ipairs(items) do
        local doc: domain.Document? = item.document
        if related then doc = nil end
        local resolve = rules.resolver(board, base, doc, bound)
        local allowed = true
        for code in pairs(used) do
            local _, err = resolve(code)
            if err and err:kind() == errors.PERMISSION_DENIED and not deny_unreadable then allowed = false
            elseif err then return nil, err end
        end
        if allowed then eligible[#eligible + 1] = item.item_id end
    end
    if #eligible == 0 then return {}, nil end
    local env, operand_err = hooks.operands(where, board.board_id, actor, board.compiled.plugins)
    if operand_err or not env then return nil, operand_err end
    local node, err = predicates.compile(board.compiled, board.board_id, actor, where, base, hooks, env)
    if err or not node then return nil, err end
    local fragment, ferr = query_sql.render(node, { names = generated.names(board.board_id), dialect = dialect, board_id = board.board_id,
        visibility = query_sql.visibility(board, dialect) })
    if ferr or not fragment then return nil, ferr end
    local working_items: { [string]: domain.Item } = {}
    for id, item in pairs(working and working.items or {}) do working_items[id] = item end
    for _, item in ipairs(items) do working_items[item.item_id] = item end
    local overlay, oerr = query_sql.working_overlay(board, dialect, { items = working_items, links = working and working.links or {} })
    if oerr or not overlay then return nil, oerr end
    return item_index.match(tx, board.board_id, fragment, eligible, overlay)
end

function M.point(tx: storage_types.Executor, board: domain.Board, item: domain.Item, where: unknown, actor: string?, dialect: string, working: storage_types.WorkingState?, bound: boolean?, hooks: domain.PredicateHooks): (boolean, error?)
    local matched, err = M.matching(tx, board, { item }, where, actor, dialect, working, true, bound, hooks)
    if err or not matched then return false, err end
    return matched[item.item_id] == true, nil
end

function M.filter(ex: storage_types.Executor, board: domain.Board, rows: { domain.Item }, where: unknown,
    dialect: string, per: integer): ({ domain.Item }?, error?)
    local fragment, err = M.compile(ex, board, where, nil, dialect)
    if err or not fragment then return nil, err end
    return item_index.filter(ex, board, rows, fragment, per)
end

function M.check(ex: storage_types.Executor, board: domain.Board, recorded: domain.Model, item: domain.Item,
    where: unknown, actor: string?, dialect: string, working: storage_types.WorkingState?, on_peer: (() -> ())?, hooks: domain.PredicateHooks): (boolean, error?)
    if where == nil then return true, nil end
    local rebound, bind_err = predicates.rebind(where, recorded, board.model)
    if bind_err then return false, bind_err end
    if on_peer then
        local peer, err = predicates.inspect(rebound, {}, 1)
        if err then return false, err end
        if peer then on_peer() end
    end
    return M.point(ex, board, item, rebound, actor, dialect, working, true, hooks)
end

return M
