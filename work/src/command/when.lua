-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Guards evaluate the command's working document through the shared predicate compiler.
local conditions = require("conditions")
local domain = require("domain")
local types = require("types")
local seams = require("seams")
local M = {}

function M.run(ctx: types.PrepareContext, recorded: domain.Model): domain.Run
        local function check(item: domain.Item, where: unknown): (boolean, error?)
        return conditions.check(ctx.db, ctx.board, recorded, item, where, ctx.actor, ctx.dialect,
            { items = ctx.items, links = ctx.links }, function() ctx.head_guard = ctx.board.applied_seq end)
    end
    return { actor = ctx.actor, at = ctx.now, principal = ctx.principal, principal_error = ctx.principal_error,
        check = check, guard = seams.guard, budget = ctx.auto }
end

return M
