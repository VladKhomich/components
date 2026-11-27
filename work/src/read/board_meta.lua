-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local job_rows = require("job_rows")
local store = require("store")
local codec = require("codec")
local board_meta = require("board_meta")
local storage = require("storage")

local M = {}

function M.public_fields(db: storage.Executor, board_id: string): ({ [string]: unknown }?, error?)
    local metadata, merr = board_meta.get(db, board_id)
    if merr then return nil, merr end
    local fields: { [string]: unknown } = {}
    if metadata then
        fields.title, fields.description, fields.icon, fields.ui_app = metadata.title, metadata.description, metadata.icon, metadata.ui_app
    end
    local board, berr = store.board(db, board_id)
    if berr then return nil, berr end
    if not board then return metadata and fields or nil, nil end
    local rebuilds, rerr = job_rows.rebuilds(db, board_id)
    if rerr then return nil, rerr end
    local rebuilding = false
    local rebuild_error = ""
    for _, row in ipairs(rebuilds or {}) do
        if row.status == "failed" then rebuild_error = codec.text(row.error) or "board rebuild failed"
        else rebuilding = true end
    end
    fields.key_prefix, fields.generation, fields.last_event_seq = board.key_prefix, board.generation, board.applied_seq
    fields.reindexing, fields.rebuild_error = rebuilding, rebuild_error
    fields.status = rebuild_error ~= "" and "error" or rebuilding and "reindexing" or "ready"
    return fields, nil
end

return M
