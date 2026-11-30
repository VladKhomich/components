-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local db = require("db")
local funcs = require("funcs")
local catalog = require("catalog")
local requests = require("requests")

local PAGE = 32
local LIMIT = 500

local function run(): ({ success: boolean, deleted: integer, needs_continue: boolean }?, error?)
    local cursor, err = db.with_db(catalog.position)
    if err or not cursor then return nil, err end
    local deleted = 0
    local next_cursor = ""
    for _, phase in ipairs(cursor:sub(1, 1) == "b" and { "b" } or { "a", "b" }) do
        local boards = phase == "b"
        local after = cursor:sub(1, 1) == phase and cursor:sub(2) or ""
        local ids, read_err = db.with_db(function(handle)
            if boards then return requests.boards(handle, after, PAGE) end
            return catalog.archived_attachments(handle, after, PAGE)
        end)
        if read_err or not ids then return nil, read_err end
        for _, id in ipairs(ids) do
            local raw, failure = funcs.call("kickside.work.templates.command:threads", { attachment = id, boundary = true })
            if failure and failure:kind() ~= errors.NOT_FOUND then return nil, failure end
            local boundary = raw :: integer?
            if boundary or (boards and failure) then
                local removed, remove_err = db.with_db(function(handle)
                    if boards then return requests.retire(handle, id, boundary, LIMIT - deleted) end
                    return catalog.retire(handle, id, boundary :: integer, LIMIT - deleted)
                end)
                if remove_err or not removed then return nil, remove_err end
                deleted = deleted + removed
                if deleted == LIMIT then
                    next_cursor = phase .. after
                    break
                end
            end
            after = id
        end
        if next_cursor ~= "" then break end
        if #ids == PAGE then
            next_cursor = phase .. after
            break
        end
    end
    local _, save_err = db.with_db(function(handle) return catalog.advance(handle, next_cursor) end)
    if save_err then return nil, save_err end
    return { success = true, deleted = deleted, needs_continue = next_cursor ~= "" }, nil
end

return { run = run }
