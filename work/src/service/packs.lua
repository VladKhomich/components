-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_repo = require("board_repo")
local database = require("database")
local storage = require("storage")
local requests = require("requests")
local catalog = require("catalog")
local planner = require("planner")
local packs = require("packs")
local component = require("component")
local consts = require("consts")
local types = require("types")
local M = {}
function M.list_packs(input: unknown): (types.PackDiscovery?, error?)
    local err = requests.parse("list_packs", input)
    if err then return nil, err end
    return catalog.list()
end
function M.pack_plan(input: unknown): (types.PackPlan?, error?)
    local err = requests.parse("pack_plan", input)
    if err then return nil, err end
    local execution, perr = planner.plan(input :: types.PackRequest)
    if perr or not execution then return nil, perr end
    return execution.plan, nil
end
function M.pack_apply(input: unknown): (types.PackResult?, error?)
    local err = requests.parse("pack_apply", input)
    if err then return nil, err end
    return packs.apply(input :: types.PackRequest)
end
function M.fleet(input: unknown): (types.PackFleet?, error?)
    local err = requests.parse("list", input, "kickside.work:packs")
    if err then return nil, err end
    local request = input :: { pack: string?, limit: integer?, after: integer? }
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
