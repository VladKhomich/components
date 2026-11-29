-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local component = require("component")
local database = require("database")
local board_meta = require("board_meta")
local storage = require("storage")

local M = {}

function M.publish(input: storage.MetaInput): (storage.Published?, error?)
    local board_id = input.thread_id
    if type(board_id) ~= "string" or board_id == "" then return { published = false }, nil end
    local fields, err = database.with_db(function(db: storage.Database): ({ [string]: unknown }?, error?)
        return board_meta.public_fields(db, board_id)
    end)
    if err then return nil, err end
    if not fields then return { published = false }, nil end
    local ok, write_err = component.set_meta(board_id, fields, {
        delete_keys = { "item_count", "open_count", "completed_count", "trashed_count", "category_counts", "generation", "last_event_seq" },
    })
    if not ok then return nil, write_err end
    return { published = true }, nil
end

return M
