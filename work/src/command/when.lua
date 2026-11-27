-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Guards evaluate the command's working document through the shared predicate compiler.
local predicates = require("predicates")
local conditions = require("conditions")
local domain = require("domain")
local types = require("types")
local seams = require("seams")
local M = {}

function M.run(ctx: types.PrepareContext, recorded: domain.Model): domain.Run
    local function check(item: domain.Item, where: unknown): (boolean, error?)
        if where == nil then return true, nil end
        local where, bind_err = predicates.rebind(where, recorded, ctx.board.model)
        if bind_err then return false, bind_err end
        local fields: { [string]: boolean } = {}
        local peer, err = predicates.inspect(where, fields, 1)
        if err then return false, err end
        if peer then ctx.head_guard = ctx.board.applied_seq end
        return conditions.point(ctx.db, ctx.board, item, where, ctx.actor, ctx.dialect, { items = ctx.items, links = ctx.links }, true)
    end
    return { actor = ctx.actor, at = ctx.now, principal = ctx.principal, principal_error = ctx.principal_error,
        check = check, guard = seams.guard, budget = ctx.auto }
end

return M
