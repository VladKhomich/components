-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Plugin services admit through active host intent and effective configuration.
local storage_types = require("storage_types")
local access = require("access")
local budget = require("budget")
local rows = require("rows")
local catalog = require("catalog")
local authoring = require("authoring")
local plugins = require("plugins")
local defaults = require("defaults")
local component = require("component")
local types = require("types")
local domain = require("domain")
local M = {}

function M.context(request: domain.PluginContextRequest): (domain.PluginContext?, error?)
    return budget.run(request, function(context: types.ReadContext): (domain.PluginContext?, error?)
        local grants, aerr = access.effective(request.board_id)
        if aerr or not grants then return nil, aerr end
        context.admitted[request.board_id] = true
        local selected, err = access.with_snapshot(request.board_id, nil, function(tx: storage_types.Executor, board: domain.Board): (types.PluginSelection?, error?)
            local row, rerr = rows.active(tx, board.board_id, request.plugin)
            if rerr then return nil, rerr end
            if row then return { state = row }, nil end
            return nil, errors.new({ kind = errors.NOT_FOUND, message = "plugin is inactive", details = { code = "plugin_inactive", plugin = request.plugin } })
        end, context)
        if err or not selected then return nil, err end
        local manifest, merr = catalog.load(request.plugin)
        if merr or not manifest then return nil, merr end
        local state = selected.state
        local config, cerr = catalog.effective(manifest, defaults.namespace, state.config)
        if cerr or not config then return nil, cerr end
        return { as_of = selected.as_of, generation = selected.generation, access = grants,
            attachment_id = state.attachment_id, interface_version = manifest.interface_version, config = config, lifecycle = state.lifecycle,
            projections = plugins.projection_states(request.board_id, manifest) }, nil
    end)
end

type OptionSelection = domain.ReadStamp & { states: { domain.PluginState }, activations: { domain.PluginDecl } }

function M.options(request: domain.SchemaGetRequest): (domain.PluginOptions?, error?)
    return budget.run(request, function(context: types.ReadContext): (domain.PluginOptions?, error?)
        local selected, err = access.with_snapshot(request.board_id, nil, function(tx: storage_types.Executor, board: domain.Board): (OptionSelection?, error?)
            local states, serr = rows.list(tx, board.board_id)
            if serr then return nil, serr end
            return { states = states or {}, activations = board.compiled.plugins or {} }, nil
        end, context, nil, nil, component.ACCESS.ADMIN :: integer)
        if err then
            if (err:details() or {}).code ~= "board_schema_missing" then return nil, err end
            selected = { as_of = 0, generation = 0, states = {}, activations = {} }
        end
        if not selected then return nil, err end
        local listed, lerr, seams = plugins.list(request.board_id, selected.states, selected.activations, false, true)
        if lerr or not listed then return nil, lerr end
        local field_types, terr = catalog.field_types()
        if terr then return nil, terr end
        local options, oerr = authoring.list(seams or {})
        if oerr or not options then return nil, oerr end
        plugins.projections(request.board_id, listed)
        return { as_of = selected.as_of, generation = selected.generation, plugins = listed, field_types = field_types,
            guards = options.guards, scopes = options.scopes, ui_apps = options.ui_apps }, nil
    end)
end
return M
