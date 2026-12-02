-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local dates = require("dates")
local rounding = require("rounding")
local types = require("types")
local M = {}

local function invalid(code: string, message: string): error
    return errors.new({ kind = errors.INVALID, message = message, details = { code = code } })
end

function M.missing(): error
    return errors.new({ kind = errors.NOT_FOUND, message = "Work item or worklog is unavailable on this board",
        details = { code = "worklog_not_found" } })
end

local function positive(value: unknown): integer?
    return type(value) == "number" and value > 0 and math.tointeger(value) or nil
end

local function identifier(value: unknown): boolean
    return type(value) == "string" and #value > 0 and #value <= 255 and not value:find("\0", 1, true)
end

function M.validate(raw: unknown, operation: string): error?
    if type(raw) ~= "table" then return invalid("worklog_request_invalid", "Expected a worklog request object") end
    local input = raw :: { [string]: unknown }
    if not identifier(input.board_id) then return invalid("worklog_board_invalid", "A board ID is required") end
    if operation == "create" then
        if not identifier(input.item) then return invalid("worklog_item_invalid", "An item ID is required") end
        if not identifier(input.key) then return invalid("worklog_key_invalid", "A replay key is required") end
    else
        if not identifier(input.id) then return invalid("worklog_id_invalid", "A worklog ID is required") end
        if not positive(input.expected_version) then return invalid("worklog_version_invalid", "An expected worklog version is required") end
    end
    if operation == "delete" then return nil end
    if operation == "create" or input.minutes ~= nil then
        local minutes = positive(input.minutes)
        if not minutes or minutes > rounding.MAX_MINUTES then
            return invalid("worklog_minutes_invalid", "Minutes must be a positive integer of at most 525600")
        end
    end
    if operation == "create" or input.work_date ~= nil then
        local err = dates.calendar_date(input.work_date)
        if err then return err end
    end
    if input.note ~= nil then
        local length = type(input.note) == "string" and not input.note:find("\0", 1, true) and utf8.len(input.note)
        if not length or length > 8192 then
            return invalid("worklog_note_invalid", "Note must be plain UTF-8 text of at most 8192 characters")
        end
    end
    if operation == "edit" and input.minutes == nil and input.work_date == nil and input.note == nil then
        return invalid("worklog_request_invalid", "An edit needs minutes, a work date or a note")
    end
    return nil
end

function M.fingerprint_input(request: types.Create): { [string]: string | integer }
    return { item = request.item, minutes = request.minutes, work_date = request.work_date, note = request.note }
end

return M
