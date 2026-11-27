-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local ctx = require("ctx")
local resolve = require("resolve")
local security = require("security")
local text = require("text")
local types = require("types")

local function resolve_ids(request: types.ResolverRequest): (types.Resolution?, error?)
    local selected = ctx.get("work_search") :: types.Selection?
    if not security.can("kickside.work.search.resolve", "kickside.work:search_resolver")
        or not selected or selected.board_id ~= request.board_id or (selected.scope ~= text.TEXT and selected.scope ~= text.KEY)
        or not selected.generation or not selected.as_of or type(selected.restricted) ~= "boolean" then
        return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "Work Search requires an adopted Work query scope",
            details = { code = "search_path_required" } })
    end
    return resolve.resolve_ids(request, selected)
end

return { resolve_ids = resolve_ids }
