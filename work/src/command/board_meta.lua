-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local component = require("component")
local security = require("security")
local database = require("database")
local board_meta = require("board_meta")
local storage = require("storage")

local M = {}

function M.publish(input: storage.MetaInput): (storage.Published?, error?)
    local board_id = input.thread_id
    if type(board_id) ~= "string" or board_id == "" then return { published = false }, nil end
    local can_publish, permission_err = security.can("work.meta.publish", "kickside.work.command:publish_meta")
    if permission_err then return nil, permission_err end
    if not can_publish then
        local admitted = false
        local denial: error? = nil
        for _, mask in ipairs({ component.ACCESS.READ, component.ACCESS.WRITE, component.ACCESS.ADMIN }) do
            local _, access_err = component.validate_access(board_id, mask :: integer)
            if not access_err then admitted = true; break end
            denial = access_err :: error
            if not errors.is(denial, errors.PERMISSION_DENIED) and not errors.is(denial, errors.NOT_FOUND) then return nil, denial end
        end
        if not admitted then return nil, denial end
    end
    local fields, err = database.with_db(function(db: storage.Database): ({ [string]: unknown }?, error?)
        return board_meta.public_fields(db, board_id)
    end)
    if err then return nil, err end
    if not fields then return { published = false }, nil end
    local ok, write_err = component.set_meta(board_id, fields, { trusted_runtime = true, delete_keys = { "item_count", "open_count", "completed_count", "trashed_count", "category_counts" } })
    if not ok then return nil, write_err end
    return { published = true }, nil
end

return M
