-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local resources = require("resources")
local catalog = require("catalog")
local pack_catalog = require("pack_catalog")
local merge = require("merge")
local schema_commands = require("schema_commands")
local schema_plan = require("schema_plan")
local writer = require("writer")
local database = require("database")
local domain = require("domain")
local commands = require("commands")
local views = require("views")
local M = {}
function M.initial_prefix(board_id: string, requested: string?, declared: string?): string
    return requested or declared or ("W" .. board_id:gsub("-", ""):sub(1, 9):upper())
end

function M.plan(request: domain.PackRequest): (commands.PackExecution?, error?)
    local aerr = writer.require_access(request.board_id, writer.admin_access())
    if aerr then return nil, aerr end
    local pack, perr = catalog.load(request.pack, request.version)
    if perr or not pack then return nil, perr end
    for _, plugin in ipairs(pack.plugins) do
        if plugin.problem then return nil, errors.new({ kind = errors.INVALID, message = plugin.problem.message,
            details = { code = plugin.problem.code, plugin = plugin.plugin } }) end
    end
    local snapshot, serr = database.with_db(function(db)
        local current, err = schema_commands.current_schema(db, request.board_id, request.expected_generation)
        if not current then return nil, err end
        if not pack.data.additive then
            err = schema_plan.check_pack_install(db, request.board_id, current.board)
            if err then return nil, err end
        end
        return current, nil
    end)
    if not snapshot then return nil, serr end
    local board, local_decl = snapshot.board, snapshot.declaration
    local generation = board and board.generation or 0
    local incoming = pack_catalog.declaration(pack.data)
    local base = board and board.pack_base and pack_catalog.declaration(board.pack_base :: domain.PackData) or nil
    if pack.data.additive and not base then base = { policy = {}, scopes = {} } end
    local merged, conflicts = merge.schema(base, local_decl, incoming, request.resolutions)
    merged.key_prefix = board and board.key_prefix or M.initial_prefix(request.board_id, request.declaration and request.declaration.key_prefix, incoming.key_prefix)
    local proposals = merge.maps(local_decl, merged)
    for _, process in ipairs(merged.processes or {}) do process.map = request.maps and request.maps[process.id] or nil end
    local managed, resource_conflicts, resource_refused, resource_err = resources.plan(request.board_id,
        board and board.pack_base and (board.pack_base :: domain.PackData) or nil, pack.data, request.resolutions)
    if resource_err or not managed then return nil, resource_err end
    for _, conflict in ipairs(resource_conflicts or {}) do conflicts[#conflicts + 1] = conflict end
    local prepared: commands.SchemaPlan? = nil
    local plan: { generation: integer, class: string, changes: { domain.SchemaChange }, refused: { domain.SchemaChange }, migration: string? }
    if local_decl and local_decl.visibility and not merged.visibility then
        local change: domain.SchemaChange = { code = "visibility", what = "visibility.remove", class = "refused" }
        plan = { generation = generation + 1, class = "refused", changes = { change }, refused = { change },
            migration = "create the board with the new visibility declaration and move its items" }
    else
        local classified, err = schema_commands.prepare_schema({ board_id = request.board_id, expected_generation = request.expected_generation,
            declaration = merged, plugin_configs = request.plugin_configs, pack = { id = pack.id, version = pack.version, digest = pack.digest, base = { additive = pack.data.additive } } }, snapshot)
        if err or not classified then return nil, err end
        prepared = classified
        plan = schema_plan.describe(classified)
        for _, view in ipairs(managed.views) do
            local view_err = views.validate(request.board_id, view.view, classified.compiled)
            if view_err then return nil, view_err end
        end
    end
    for _, change in ipairs(resource_refused or {}) do
        plan.refused[#plan.refused + 1] = change
        plan.changes[#plan.changes + 1] = change
    end
    if #(resource_refused or {}) > 0 then
        plan.class = "refused"
        plan.migration = "install a new named component and delete the old component through its owning contract before upgrading"
    end
    local public: domain.PackPlan = { pack = pack.id, version = pack.version, digest = pack.digest, generation = plan.generation, class = plan.class,
        changes = plan.changes, refused = plan.refused, migration = plan.migration, declaration = merged,
        conflicts = conflicts, maps = proposals, views = managed.views, automations = managed.automations,
        traits = managed.traits, plugins = pack.requires, base = pack.data, initial = not board or not board.pack }
    return { plan = public, prepared = prepared, plugin_configs = request.plugin_configs }, nil
end
return M
