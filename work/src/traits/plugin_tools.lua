-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_client = require("board_client")
local contract = require("contract")
local domain = require("domain")
local types = require("types")

local M = {}

local function build(context: types.Map, reads_only: boolean): (types.Contribution?, error?)
    local tools: { types.Tool } = {}
    if context.board_id == nil then return { tools = tools }, nil end
    local board, err = board_client.board()
    local schema: domain.SchemaView?
    if board then schema, err = board:get_schema({ board_id = context.board_id :: string }) end
    if err then
        if err:kind() == errors.PERMISSION_DENIED then return { tools = tools }, nil end
        return nil, err
    end
    local seen: { [string]: boolean } = {}
    for _, plugin in ipairs((schema :: domain.SchemaView).plugins or {}) do
        if plugin.active and plugin.installed and not plugin.problem then
            local reads: { [string]: boolean } = {}
            if reads_only and #plugin.tools > 0 then
                local definition, derr = contract.get("kickside.work:plugin")
                if derr then return nil, derr end
                local client, oerr = definition:open(plugin.plugin)
                if oerr and oerr:kind() ~= errors.PERMISSION_DENIED and oerr:kind() ~= errors.NOT_FOUND then return nil, oerr end
                if client then
                    local described, refused = client:describe(table.create(0, 1))
                    if refused then return nil, refused :: error end
                    local descriptor = described :: domain.PluginDescription
                    for _, tool in ipairs(descriptor.capabilities and descriptor.capabilities.tools or {}) do
                        if tool.access == "read" then reads[tool.id] = true end
                    end
                end
            end
            for _, id in ipairs(plugin.tools) do
                if not seen[id] and (not reads_only or reads[id]) then
                    seen[id] = true
                    tools[#tools + 1] = { id = id }
                end
            end
        end
    end
    return { tools = tools }, nil
end

function M.working(_prompt: string, context: types.Map): (types.Contribution?, error?) return build(context, false) end
function M.reads_only(_prompt: string, context: types.Map): (types.Contribution?, error?) return build(context, true) end
return M
