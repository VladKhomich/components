-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local operation_status = require("operation_status")
local work_types = require("work_types")
local writer = require("writer")
local receipts = require("receipts")
local query = require("query")
local database = require("database")
local repository = require("repository")
local operation_commands = require("operation_commands")
local limits = require("limits")
local plugin_lifecycle = require("plugin_lifecycle")
local M = {}

function M.start(request: work_types.BulkRequest): (work_types.OperationStatus?, error?)
    local err = writer.require_access(request.board_id, writer.write_access())
    if err then return nil, err end
    local reconcile_err = plugin_lifecycle.reconcile(request.board_id)
    if reconcile_err then return nil, reconcile_err end
    for _, op in ipairs(request.ops_template) do
        if op.item ~= nil or op.op == "create" then return nil, errors.new({ kind = errors.INVALID, message = "bulk templates address each selected item", details = { code = "bulk_template_item" } }) end
    end
    local hashed = receipts.request_hash({ query = request.query, ops_template = request.ops_template })
    local owner, oerr = operation_commands.get(request.board_id, nil, "bulk", request.key)
    if oerr then return nil, oerr end
    if owner then
        local aerr = writer.owner_access(owner.board_id, owner.actor_id)
        if aerr then return nil, aerr end
        if owner.request_hash ~= hashed then return nil, receipts.conflict_of() end
        local resumed, rerr = operation_commands.resume(owner)
        if rerr or not resumed then return nil, rerr end
        return operation_status.status(resumed), nil
    end
    local settings, settings_err = limits.read()
    if settings_err or not settings then return nil, settings_err end
    if #request.ops_template > settings.bulk_batch_ops then
        return nil, errors.new({ kind = errors.INVALID, message = "bulk template exceeds bulk_batch_ops", details = { code = "bulk_template_limit" } })
    end
    request.query.board_id = request.board_id
    local ids, qerr = query.freeze(request.query)
    if qerr or not ids then return nil, qerr end
    local created, cerr = operation_commands.create(request.board_id, "bulk", request.key, hashed, { ids = ids, ops_template = request.ops_template })
    if cerr or not created then return nil, cerr end
    local aerr = writer.owner_access(created.board_id, created.actor_id)
    if aerr then return nil, aerr end
    return operation_status.status(created), nil
end
function M.status(request: work_types.OperationLocator): (work_types.OperationStatus?, error?)
    local owner, err = operation_commands.owner(request, "bulk")
    if err or not owner then return nil, err end
    return operation_status.status(owner), nil
end
function M.cancel(request: work_types.OperationLocator): (work_types.OperationStatus?, error?)
    local owner, err = operation_commands.owner(request, "bulk")
    if err or not owner then return nil, err end
    local reconcile_err = plugin_lifecycle.reconcile(owner.board_id)
    if reconcile_err then return nil, reconcile_err end
    if owner.status == "pending" or owner.status == "running" then
        local _, cerr = database.with_db(function(db) return repository.cancel(db, owner.board_id, owner.operation_id) end)
        if cerr then return nil, cerr end
    end
    return M.status(request)
end
return M
