-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local windows = require("windows")

type Row = { [string]: unknown }
local M = {}

local function query(db: sql.DB | sql.Transaction, template: string, args: { unknown }): ({ Row }?, error?)
    local count = 0
    local statement = template:gsub("%?", function(): string
        count = count + 1
        return "$" .. count
    end)
    return db:query(statement, args)
end

type Filter = { column: string, value: string? }
type Selection = { parts: { string }, args: { unknown }, residual: { string }, residual_args: { unknown } }

local function select_rows(attachment: string, range: windows.Window, filters: { Filter }): Selection
    local selection: Selection = {
        parts = { "attachment_id = ?", "work_date >= ?", "work_date <= ?" },
        args = { attachment, range.from, range.to },
        residual = {}, residual_args = {},
    }
    -- One equality leads the date index. Check the others within the bounded window.
    local leading = true
    for _, filter in ipairs(filters) do
        if filter.value then
            if leading then
                selection.parts[#selection.parts + 1] = filter.column .. " = ?"
                selection.args[#selection.args + 1] = filter.value
                leading = false
            else
                selection.residual[#selection.residual + 1] = filter.column .. " = ?"
                selection.residual_args[#selection.residual_args + 1] = filter.value
            end
        end
    end
    return selection
end

local function window(ex: sql.DB | sql.Transaction, source: string, columns: string, selection: Selection,
    order: string, count: integer): ({ Row }?, error?)
    local args = selection.args
    args[#args + 1] = count
    local candidates = "SELECT " .. columns .. " FROM " .. source .. " WHERE "
        .. table.concat(selection.parts, " AND ") .. " ORDER BY " .. order .. " LIMIT ?"
    if #selection.residual == 0 then return query(ex, candidates, args) end
    for _, arg in ipairs(selection.residual_args) do args[#args + 1] = arg end
    return query(ex, "WITH candidates AS (" .. candidates .. ") SELECT *, CASE WHEN "
        .. table.concat(selection.residual, " AND ")
        .. " THEN 1 ELSE 0 END AS selected FROM candidates ORDER BY " .. order, args)
end

function M.worklog_window(tx: sql.DB | sql.Transaction, attachment: string, range: windows.Window, item: string?, person: string?,
    after: Row?, newest: boolean, limit: integer): ({ Row }?, error?)
    local selection = select_rows(attachment, range, {
        { column = "item_id", value = item }, { column = "person_id", value = person },
    })
    if after then
        selection.parts[#selection.parts + 1] = newest and "(work_date, entry_id) < (?, ?)" or "(work_date, entry_id) > (?, ?)"
        selection.args[#selection.args + 1], selection.args[#selection.args + 2] = after.work_date, after.id
    end
    local order = newest and "work_date DESC, entry_id DESC" or "work_date, entry_id"
    return window(tx, "kickside_work_time_worklog",
        "work_date, entry_id, item_id, person_id, sprint_id, minutes, version, note",
        selection, order, limit)
end

function M.daily_window(tx: sql.DB | sql.Transaction, attachment: string, range: windows.Window, person: string?, sprint: string?, item: string?,
    count: integer): ({ Row }?, error?)
    local selection = select_rows(attachment, range, {
        { column = "person_id", value = person }, { column = "sprint_id", value = sprint },
        { column = "item_id", value = item },
    })
    return window(tx, "kickside_work_time_daily", "work_date, item_id, person_id, sprint_id, minutes, entry_count",
        selection, "work_date, item_id, person_id, sprint_id", count)
end

function M.next_person(tx: sql.Transaction, attachment: string, after: string): (string?, error?)
    local rows, err = query(tx, [[SELECT person_id FROM kickside_work_time_daily
        WHERE attachment_id = ? AND person_id > ? ORDER BY person_id LIMIT 1]], { attachment, after })
    return rows and rows[1] and rows[1].person_id :: string?, err
end

function M.next_date(tx: sql.Transaction, attachment: string, person: string, first: string, last: string): (string?, error?)
    local rows, err = query(tx, [[SELECT work_date FROM kickside_work_time_daily
        WHERE attachment_id = ? AND person_id = ? AND work_date >= ? AND work_date <= ? ORDER BY work_date LIMIT 1]],
        { attachment, person, first, last })
    return rows and rows[1] and rows[1].work_date :: string?, err
end

return M
