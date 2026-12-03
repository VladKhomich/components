-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_repo = require("board_repo")
local job_repo = require("job_repo")
local rebuild_rules = require("rebuild_rules")
local domain = require("domain")
local codec = require("codec")
local storage = require("storage")

local M = {}

function M.public_fields(db: storage.Executor, board_id: string): ({ [string]: unknown }?, error?)
    local metadata, merr = board_repo.get_meta(db, board_id)
    if merr then return nil, merr end
    local fields: { [string]: unknown } = {}
    if metadata then
        fields.title, fields.description, fields.icon, fields.ui_app = metadata.title, metadata.description, metadata.icon, metadata.ui_app
    end
    local board, berr = board_repo.get(db, board_id)
    if berr then return nil, berr end
    if not board then return metadata and fields or nil, nil end
    local rebuilds, rerr = job_repo.rebuilds(db, board_id)
    if rerr then return nil, rerr end
    local rebuilding = false
    local rebuild_error = ""
    for _, row in ipairs(rebuilds or {}) do
        if row.status == "failed" then rebuild_error = codec.text(row.error) or "board rebuild failed"
        else rebuilding = true end
    end
    local migration, migration_err = job_repo.migration_status(db, board_id)
    if migration_err then return nil, migration_err end
    local failed = rebuild_error ~= "" or migration == "failed"
    local migrating = migration == "pending" or migration == "running"
    fields.key_prefix = board.key_prefix
    fields.reindexing, fields.rebuild_error = rebuilding, rebuild_error
    fields.status = failed and "error" or migrating and "migrating" or rebuilding and "reindexing" or "ready"
    return fields, nil
end

function M.rebuilding(tx: storage.Executor, board: domain.Board, used: { [string]: boolean }): (boolean, error?)
    local rows, err = job_repo.rebuilds(tx, board.board_id)
    if err then return false, err end
    for _, row in ipairs(rows or {}) do
        local state: domain.JsonObject? = nil
        if row.job_type == "reindex" then
            local decode_err: error?
            state, decode_err = codec.stored(row.key, {} :: domain.JsonObject)
            if decode_err then return false, decode_err end
        end
        if rebuild_rules.blocked(row.job_type, state, board.compiled.fields, used) then
            if row.status == "failed" then
                return false, errors.new({ kind = errors.UNAVAILABLE, retryable = false, message = codec.text(row.error) or "board rebuild failed",
                    details = { code = "rebuild_failed" } })
            end
            return true, nil
        end
    end
    return false, nil
end

return M
