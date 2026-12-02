-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local requests = require("requests")
local catalog = require("catalog")
local planner = require("planner")
local packs = require("packs")
local read = require("read")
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
    return read.fleet(input :: { pack: string?, limit: integer?, after: integer? })
end
return M
