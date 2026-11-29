-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_repo = require("board_repo")
local database = require("database")
local storage = require("storage")
local catalog = require("catalog")
local component = require("component")
local consts = require("consts")
local types = require("types")
local M = {}
function M.fleet(request: { pack: string?, limit: integer?, after: integer? }): (types.PackFleet?, error?)
    local limit, after = request.limit or 50, request.after or 0
    local boards, berr = component.query({ impl_ids = { consts.BOARD_IMPL }, access_mask = component.ACCESS.ADMIN :: integer,
        order_by = { field = "component_id", direction = "ASC" }, limit = limit + 1, offset = after })
    if berr then return nil, berr :: error end
    local more = #(boards or {}) > limit
    local ids: { unknown } = {}
    for i = 1, math.min(#(boards or {}), limit) do
        ids[i] = boards[i].component_id
    end
    if #ids == 0 then return { boards = {} }, nil end
    local rows, rerr = database.with_db(function(db: storage.Database): ({ storage.PackRow }?, error?)
        return board_repo.packs(db, ids, request.pack)
    end)
    if rerr or not rows then return nil, rerr end
    local result: { types.FleetRow } = {}
    local revisions: { [string]: types.PackRevision | false } = {}
    for _, row in ipairs(rows) do
        local current = revisions[row.pack]
        if current == nil then
            local revision, err = catalog.revision(row.pack)
            if err then return nil, err end
            current = revision or false
            revisions[row.pack] = current
        end
        result[#result + 1] = { board_id = row.board_id, pack = row.pack, version = row.version, digest = row.digest,
            outdated = catalog.is_outdated(current or nil, row.version, row.digest) }
    end
    return { boards = result, next = more and (after + limit) or nil }, nil
end
return M
