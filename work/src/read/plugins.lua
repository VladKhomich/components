-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- The host answers one plugin shape for schema reads, options and service admission.
local contract = require("contract")
local catalog = require("catalog")
local plugin_rules = require("plugin_rules")
local defaults = require("defaults")
local threads = require("threads")
local json = require("json")
local feed = require("feed")
local read_types = require("read_types")
local types = require("types")
local M = {}

function M.lifecycle(row: types.PluginState, plugin: types.Plugin): types.PluginLifecycle
    if plugin.described_digest ~= row.described_digest and (row.described_digest ~= "" or row.lifecycle.state ~= "pending") then
        return { state = "stale" }
    end
    return row.lifecycle
end

function M.failure(err: error): types.PluginError
    local details = err:details()
    local code = details and details.code :: string?
    return { kind = err:kind(), code = code, message = err:message(),
        floor = code == "plugin_projection_gap" and details.floor :: integer? or nil }
end

function M.list(board_id: string, desired: { types.PluginState }, activations: { types.PluginDecl }, historical: boolean?, options: boolean?): ({ types.PluginView }?, error?, { [string]: { [string]: boolean } }?)
    local installed, err = contract.find_implementations("kickside.work:plugin")
    if err then return nil, err end
    local ids: { [string]: boolean } = {}
    local owned: { [string]: types.PluginState } = {}
    local active: { [string]: types.PluginDecl } = {}
    for _, id in ipairs(installed or {}) do ids[id] = true end
    for _, row in ipairs(desired) do owned[row.plugin] = row end
    for _, entry in ipairs(activations) do active[entry.use] = entry; if ids[entry.use] == nil then ids[entry.use] = false end end
    if not historical then
        for id in pairs(owned) do if ids[id] == nil then ids[id] = false end end
    end
    local out: { types.PluginView } = {}
    local seams: { [string]: { [string]: boolean } } = {}
    for id in pairs(ids) do
        local activation, row = active[id], owned[id]
        local plugin, perr, known_config_schema = catalog.load(id, ids[id])
        local code = perr and (perr:details() or {}).code
        local admitted = code ~= "plugin_not_admitted" and code ~= "unknown_plugin"
        if admitted or activation or (row and not historical) then
            local view: types.PluginView = { plugin = id, installed = admitted, active = activation ~= nil,
                requires = {}, tools = {}, projections = table.create(0, 1), lifecycle = { state = "ready" } }
            if plugin then
                view.interface_version = plugin.interface_version
                view.title, view.description, view.icon, view.category = plugin.title, plugin.description, plugin.icon, plugin.category
                view.requires, view.tools = plugin.requires, plugin_rules.tool_ids(plugin.tools)
                if options then
                    view.config_schema = plugin.config_schema
                    seams[id] = {}
                    for _, seam in ipairs(plugin.seams) do seams[id][seam] = true end
                end
            elseif options then
                view.config_schema = known_config_schema
            end
            if row and not activation and not historical then
                view.lifecycle, view.attachment_id = row.lifecycle, row.attachment_id
            end
            if activation then
                view.attachment_id = activation.attachment_id
                view.version, view.digest = activation.schema and activation.schema.version, activation.schema and activation.schema.digest
                if row and row.attachment_id == activation.attachment_id then
                    view.lifecycle = row.lifecycle
                    if plugin then
                        view.config, perr = catalog.effective(plugin, defaults.namespace, row.config)
                        if not historical and not perr then view.lifecycle = M.lifecycle(row, plugin) end
                    end
                else view.lifecycle = { state = "pending" } end
            end
            if perr and (activation or not row or historical) then
                view.lifecycle = { state = "failed", error = M.failure(perr) }
                if perr:kind() == errors.INVALID or code == "plugin_not_admitted" then
                    view.problem = { code = perr:details().code :: string, message = perr:message() }
                end
            end
            out[#out + 1] = view
        end
    end
    table.sort(out, function(a: types.PluginView, b: types.PluginView): boolean
        if a.active ~= b.active then return a.active end
        return a.plugin < b.plugin
    end)
    return out, nil, seams
end
function M.projection_states(board_id: string, plugin: types.Plugin): { [string]: types.PluginProjectionState }
    local out: { [string]: types.PluginProjectionState } = table.create(0, 1)
    local client, err = threads.open()
    for _, p in ipairs(plugin.projections) do
        local state: types.PluginProjectionState = { last_seq = 0, start_seq = p.start_seq, parked = false, bootstrapping = p.input == "state" }
        local failure = err
        if client then
            local raw, rerr = client:get_projection_cursor({ thread_id = board_id, kind = p.kind, projection_key = "kickside.work.plugin:" .. plugin.id })
            failure = rerr
            if raw then
                local pair = raw :: read_types.ProjectionRegistration
                local body = pair.projection.body
                if type(body) == "string" then body, failure = json.decode(body) end
                state.last_seq, state.parked, state.error = pair.cursor.last_seq, pair.cursor.status == "invalid", pair.cursor.last_error
                if not failure and p.input == "state" then
                    local token = (body :: read_types.ProjectionBody).token
                    if token then
                        local decoded, terr = feed.decode(token)
                        failure = terr
                        if decoded then state.bootstrapping = decoded.bootstrapping end
                    end
                end
            end
        end
        if failure then
            local details = failure:details()
            state.error = { kind = failure:kind(), code = details and details.code, message = failure:message() }
        end
        out[p.kind] = state
    end
    return out
end

function M.projections(board_id: string, listed: { types.PluginView })
    for _, view in ipairs(listed) do
        if view.active and not view.problem then
            local plugin, err = catalog.load(view.plugin)
            if plugin then view.projections = M.projection_states(board_id, plugin)
            elseif err then view.lifecycle = { state = "failed", error = M.failure(err) } end
        end
    end
end
return M
