-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")
local M = {}
local registered,removed,limit=0,0,0
local inactive=false
function M.reset(value: boolean) registered,removed,limit=0,0,0;inactive=value end
function M.counts() return {registered=registered,removed=removed,limit=limit} end
function M.open() return {list_projections=function(_self: unknown,input: {limit: integer})
    limit=input.limit
    local projections={}
    if inactive then for i=1,input.limit do projections[#projections+1]={id=tostring(i),kind="old",projection_key="kickside.work.plugin:fixture"} end end
    return {projections=projections,projections_has_more=inactive,projections_cursor="next"},nil
end,remove_projection=function(_self: unknown,_input: unknown) removed=removed+1;return true,nil end,
get_projection_cursor=function(_self: unknown,_input: unknown) return nil,nil end,
register_projection=function(_self: unknown,_input: unknown) registered=registered+1;return true,nil end},nil end
function M.row(): types.PluginState
    return { plugin = "fixture", active = not inactive, config = {}, revision = 1, applied_revision = 0,
        progress = {}, attachment_id = "fixture", impl_id = "app:fixture", phase = "attached", lifecycle = { state = "pending" }, described_digest = "" }
end
function M.load(_id: string)
    local projections={}
    for i=1,25 do projections[i]={kind="fixture" .. i,input="state",worker="app:fixture",revision="1"} end
    return {projections=projections},nil
end
function M.effective(_plugin: unknown,_load_defaults: unknown,_config: unknown) return {},nil end
function M.ensure(_board: string,_row: unknown) return nil end
function M.remove(_board: string,_row: unknown) return nil end
return M
