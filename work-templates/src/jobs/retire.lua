-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local db = require("db")
local funcs = require("funcs")
local catalog = require("catalog")
local requests = require("requests")

local function run(input: { cursor: string? }?): ({ success: boolean, deleted: integer, needs_continue: boolean, cursor: string? }?, error?)
    local cursor = input and input.cursor or ""
    local boards = cursor:sub(1, 1) == "b"
    local after = cursor:sub(2)
    local ids, err = db.with_db(function(handle)
        if boards then return requests.boards(handle, after, 32) end
        return catalog.archived_attachments(handle, after, 32)
    end)
    if err or not ids then return nil, err end
    local deleted = 0
    for _, id in ipairs(ids) do
        local boundary, failure = funcs.call("kickside.work.templates.command:threads", { attachment = id, boundary = true })
        if failure and failure:kind() ~= errors.NOT_FOUND then return nil, failure end
        if boundary or (boards and failure) then
            local floor = boundary :: integer? or math.maxinteger
            local removed, remove_err = db.with_db(function(handle)
                if boards then return requests.retire(handle, id, floor, 500 - deleted) end
                return catalog.retire(handle, id, floor, 500 - deleted)
            end)
            if remove_err or not removed then return nil, remove_err end
            deleted = deleted + removed
            if deleted == 500 then
                return { success = true, deleted = deleted, needs_continue = true, cursor = (boards and "b" or "a") .. after }, nil
            end
        end
        after = id
    end
    if #ids == 32 then
        return { success = true, deleted = deleted, needs_continue = true, cursor = (boards and "b" or "a") .. after }, nil
    end
    return { success = true, deleted = deleted, needs_continue = not boards, cursor = not boards and "b" or nil }, nil
end

return { run = run }
