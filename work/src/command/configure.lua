-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Plugin configuration is validated at the attachment and recorded on the board thread.
local storage_types = require("storage_types")
local catalog = require("catalog")
local plugin_lifecycle = require("plugin_lifecycle")
local funcs = require("funcs")
local defaults = require("defaults")
local schema_commands = require("schema_commands")
local plugin_rows = require("plugin_rows")
local read_threads = require("read_threads")
local threads = require("threads")
local receipts = require("receipts")
local writer = require("writer")
local consts = require("consts")
local domain = require("domain")
local access = require("access")
local types = require("types")
local limits = require("limits")
local M = {}

function M.configure_plugin(request: domain.ConfigureRequest): (domain.ConfigureResult?, error?)
    local trace_context, trace_err = receipts.trace(request.trace_context, "work.configure")
    if trace_err then return nil, trace_err end
    local aerr = writer.require_access(request.board_id, writer.admin_access())
    if aerr then return nil, aerr end
    local manifest, merr = catalog.load(request.plugin)
    if merr or not manifest then return nil, merr end
    local config = request.config
    local affects_schema = config ~= nil and manifest.schema and manifest.schema.provider ~= nil
    local snapshot, snapshot_err = access.with_snapshot(request.board_id, nil, function(tx: storage_types.Executor, board: domain.Board, _dialect: string): (types.ConfigureSelection?, error?)
        local plugin, rerr = plugin_rows.active(tx, board.board_id, request.plugin)
        if rerr then return nil, rerr end
        if plugin then return { plugin = plugin, schema_version = board.schema_version }, nil end
        return nil, errors.new({ kind = errors.NOT_FOUND, message = "plugin is inactive", details = { code = "plugin_inactive", plugin = request.plugin } })
    end, { admitted = { [request.board_id] = true }, holders = {} })
    if snapshot_err or not snapshot then return nil, snapshot_err end
    if config ~= nil then
        local effective, cerr = catalog.effective(manifest, defaults.namespace, config)
        if cerr or not effective then return nil, cerr end
        local invalid = catalog.validate_config(request.plugin, effective)
        if invalid then return nil, invalid end
    end
    if config ~= nil and affects_schema then
        local applied, err = schema_commands.apply_schema({
            board_id = request.board_id, declaration = {}, expected_generation = snapshot.generation,
            plugin_configs = { [request.plugin] = config }, trace_context = trace_context,
        })
        if err or not applied then return nil, err end
        return { attachment_id = snapshot.plugin.attachment_id, as_of = applied.as_of, seq = applied.seq }, nil
    end
    local deadline, deadline_err = limits.deadline("command_deadline_ms")
    if deadline_err or not deadline then return nil, deadline_err end
    local reconcile_err = plugin_lifecycle.reconcile(request.board_id)
    if reconcile_err then return nil, reconcile_err end
    local selected = snapshot.plugin
    local seq, err
    if config == nil then
        local result, rerr = funcs.call("kickside.work.command:plugin_rebuild", { board_id = request.board_id,
            plugin = request.plugin, schema_version = snapshot.schema_version, trace_context = trace_context })
        if rerr then return nil, rerr end
        seq = (result :: { seq: integer }).seq
    else
        local client, oerr = read_threads.open()
        if oerr or not client then return nil, oerr end
        local event: domain.Event = { trace_context = trace_context, type = consts.EVENTS.PLUGIN_CONFIGURED, subject = "plugin:" .. request.plugin,
            body = { plugin = request.plugin, config = config, attachment = selected.attachment_id,
                actor = writer.actor_id(), at = writer.stamp_now(), source = "api" } }
        seq, err = threads.append(client, request.board_id, { { group = event.subject, events = { event }, ops = {}, expect_subject = "schema", expect_version = snapshot.schema_version, caller_expect = true } })
    end
    if err then return nil, err end
    local as_of, perr = receipts.covered(request.board_id, deadline, seq)
    if perr then return nil, perr end
    return { attachment_id = selected.attachment_id, as_of = as_of, seq = seq }, nil
end
return M
