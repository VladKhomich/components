-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local windows = require("windows")
local work = require("work")

type Row = { [string]: unknown }
type Scope = {
    admission: { attachment_id: string },
    board: { dialect: string? },
    names: work.GeneratedNames,
    visibility: work.Condition,
}
local M = {}

local function query(db: sql.Transaction, template: string, args: { unknown }): ({ Row }?, error?)
    local count = 0
    local statement = template:gsub("%?", function(): string
        count = count + 1
        return "$" .. count
    end)
    return db:query(statement, args)
end

local function append_args(dst: { unknown }, src: { unknown })
    for _, arg in ipairs(src) do dst[#dst + 1] = arg end
end

type Filter = { column: string, value: string? }
type Selection = { parts: { string }, args: { unknown }, residual: { string }, residual_args: { unknown } }

local function select_rows(ctx: Scope, range: windows.Window, filters: { Filter }): Selection
    local selection: Selection = {
        parts = { "attachment_id = ?", "work_date >= ?", "work_date <= ?" },
        args = { ctx.admission.attachment_id, range.from, range.to },
        residual = {}, residual_args = {},
    }
    -- One equality can lead the date index; check the other selectors inside
    -- the bounded window, with the same admission as Work item visibility.
    local leading = true
    for _, filter in ipairs(filters) do
        if filter.value then
            if leading then
                selection.parts[#selection.parts + 1] = filter.column .. " = ?"
                selection.args[#selection.args + 1] = filter.value
                leading = false
            else
                selection.residual[#selection.residual + 1] = " AND c." .. filter.column .. " = ?"
                selection.residual_args[#selection.residual_args + 1] = filter.value
            end
        end
    end
    return selection
end

local function joined(tx: sql.Transaction, ctx: Scope, source: string, columns: string, selection: Selection,
    order: string, count: integer): ({ Row }?, error?)
    local args = selection.args
    args[#args + 1] = count
    append_args(args, ctx.visibility.args)
    append_args(args, selection.residual_args)
    return query(tx, "WITH candidates AS (SELECT " .. columns .. " FROM " .. source .. " WHERE "
        .. table.concat(selection.parts, " AND ") .. " ORDER BY " .. order .. [[ LIMIT ?)
        SELECT c.*, CASE WHEN i.item_id IS NOT NULL THEN 1 ELSE 0 END AS visible
        FROM candidates c LEFT JOIN ]] .. ctx.names.item .. " i ON i.item_id = c.item_id AND i.life = 'live' AND ("
        .. ctx.visibility.sql .. ")" .. table.concat(selection.residual) .. " ORDER BY c." .. order:gsub(", ", ", c."), args)
end

function M.worklog_window(tx: sql.Transaction, ctx: Scope, range: windows.Window, item: string?, person: string?,
    after: Row?, newest: boolean, limit: integer): ({ Row }?, error?)
    local selection = select_rows(ctx, range, {
        { column = "item_id", value = item }, { column = "person_id", value = person },
    })
    if after then
        selection.parts[#selection.parts + 1] = newest and "(work_date, entry_id) < (?, ?)" or "(work_date, entry_id) > (?, ?)"
        selection.args[#selection.args + 1], selection.args[#selection.args + 2] = after.work_date, after.id
    end
    local order = newest and "work_date DESC, entry_id DESC" or "work_date, entry_id"
    return joined(tx, ctx, "kickside_work_time_worklog",
        "work_date, entry_id, item_id, person_id, sprint_id, minutes, version, note",
        selection, order, limit)
end

function M.daily_window(tx: sql.Transaction, ctx: Scope, range: windows.Window, person: string?, sprint: string?, item: string?,
    count: integer): ({ Row }?, error?)
    local selection = select_rows(ctx, range, {
        { column = "person_id", value = person }, { column = "sprint_id", value = sprint },
        { column = "item_id", value = item },
    })
    return joined(tx, ctx, "kickside_work_time_daily", "work_date, item_id, person_id, sprint_id, minutes, entry_count",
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

local function marks(ids: { string }): { string }
    local params: { string } = {}
    for _ in ipairs(ids) do params[#params + 1] = "?" end
    return params
end

local function total_item_key(ctx: Scope): string
    return ctx.board.dialect == sql.type.POSTGRES and 'i.item_id COLLATE "default"' or "i.item_id"
end

function M.visible_totals(tx: sql.Transaction, ctx: Scope, ids: { string }): ({ Row }?, error?)
    local args: { unknown } = { ctx.admission.attachment_id }
    append_args(args, ids)
    append_args(args, ctx.visibility.args)
    return query(tx, "SELECT i.item_id, t.minutes, t.entry_count FROM " .. ctx.names.item .. [[ i
        LEFT JOIN kickside_work_time_total t ON t.attachment_id = ? AND t.item_id = ]] .. total_item_key(ctx)
        .. " WHERE i.item_id IN (" .. table.concat(marks(ids), ",") .. ") AND i.life = 'live' AND (" .. ctx.visibility.sql .. ")", args)
end

function M.subtree_totals(tx: sql.Transaction, ctx: Scope, root: string, after: string, limit: integer): ({ Row }?, error?)
    -- The path index selects each descendant once. Read an indexed page before
    -- applying visibility so even a mostly hidden subtree has bounded cost.
    local args: { unknown } = { root, after, limit }
    append_args(args, ctx.visibility.args)
    args[#args + 1] = ctx.admission.attachment_id
    return query(tx, "WITH candidates AS (SELECT item_id FROM " .. ctx.names.set .. [[
        WHERE col = 'path_under' AND value_key = ? AND item_id > ? ORDER BY item_id LIMIT ?)
        SELECT c.item_id, t.minutes FROM candidates c LEFT JOIN ]] .. ctx.names.item .. [[ i
          ON i.item_id = c.item_id AND i.life = 'live' AND (]] .. ctx.visibility.sql .. [[)
        LEFT JOIN kickside_work_time_total t ON t.attachment_id = ? AND t.item_id = ]] .. total_item_key(ctx) .. " ORDER BY c.item_id", args)
end

return M
