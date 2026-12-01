-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local bulk = require("bulk")
local codec = require("codec")
local storage = require("storage")

local text, need, need_int = codec.text, codec.need, codec.need_int

local M = {}

-- intervals lists the periods an item held values of one interval field ("state", "category" or a field id),
-- or of every field when interval is nil, oldest first.
function M.list(db: storage.Executor, board_id: string, item_id: string, interval: string?, limit: integer, after: integer?): ({ storage.IntervalRow }?, error?)
    local params: storage.SqlParams = { board_id, item_id }
    local where = "board_id = $1 AND item_id = $2"
    if interval then
        params[3] = interval
        where = where .. " AND field_id = $3"
    end
    if after ~= nil then
        params[#params + 1] = after
        where = where .. " AND start_seq > $" .. #params
    end
    params[#params + 1] = limit
    local rows, err = db:query("SELECT * FROM kickside_work_interval WHERE " .. where .. " ORDER BY start_seq, field_id LIMIT $" .. #params, params)
    if err then return nil, errors.wrap(err, "interval read failed") end
    local out: { storage.IntervalRow } = {}
    for _, r in ipairs(rows or {}) do
        local row, decode_err = codec.object(r, { "started_at", "value_key", "field_id" }, { "start_seq" }, {})
        if decode_err or not row then return nil, decode_err end
        out[#out + 1] = { field_id = row.field_id :: string, start_seq = row.start_seq :: integer, value_key = row.value_key :: string,
            started_at = row.started_at :: string, ended_at = text(row.ended_at) }
    end
    return out, nil
end

function M.totals(db: storage.Executor, board_id: string, item_id: string, interval: string, now: string, dialect: string): ({ [string]: integer }?, error?)
    local function seconds(column: string): string
        if dialect == sql.type.POSTGRES then return "CAST(EXTRACT(EPOCH FROM CAST(substr(" .. column .. ", 1, 19) || 'Z' AS timestamptz)) AS bigint)" end
        return "CAST(strftime('%s', substr(" .. column .. ", 1, 19) || 'Z') AS bigint)"
    end
    local function fraction(column: string): string
        return "CASE WHEN substr(" .. column .. ",20,1) = '.' THEN CAST(substr(" .. column .. ",21,9) AS bigint) ELSE 0 END"
    end
    local diff = "(" .. fraction("finished") .. " - " .. fraction("started_at") .. ")"
    local remainder = "((" .. diff .. " % 1000000 + 1000000) % 1000000)"
    local duration = "((" .. seconds("finished") .. " - " .. seconds("started_at") .. ") * 1000 + (" .. diff .. " - " .. remainder .. ") / 1000000)"
    local rows, err = db:query("SELECT value_key, SUM(CASE WHEN " .. duration .. " < 0 THEN 0 ELSE " .. duration .. " END) AS duration FROM "
        .. "(SELECT value_key, started_at, COALESCE(ended_at, CAST($1 AS text)) AS finished FROM kickside_work_interval WHERE board_id = $2 AND item_id = $3 AND field_id = $4) periods GROUP BY value_key", { now, board_id, item_id, interval })
    if err then return nil, err end
    local out: { [string]: integer } = {}
    for _, row in ipairs(rows or {}) do
        local duration, decode_err = need_int(row, "duration")
        if decode_err or duration == nil then return nil, decode_err end

        local value_key, decode_err = need(row, "value_key")
        if decode_err or value_key == nil then return nil, decode_err end

        out[value_key] = duration
    end
    return out, nil
end

local function exec(tx: storage.Executor, statement: string, params: storage.SqlParams): error?
    local _, err = tx:execute(statement, params)
    if err then return errors.wrap(err, "interval write failed") end
    return nil
end

local COLUMNS: { storage.Column } = {}
for _, name in ipairs({ "board_id", "item_id", "field_id", "start_seq", "value_key", "started_at", "actor", "changed", "before_key" }) do
    COLUMNS[#COLUMNS + 1] = { name = name }
end

function M.insert_opens(tx: storage.Executor, rows: { storage.SqlParams }, per: integer): (unknown?, error?)
    return bulk.insert(tx, "kickside_work_interval", COLUMNS, rows, per)
end

function M.close_many(tx: storage.Executor, board_id: string, rows: { storage.SqlParams }, per: integer,
    by_field: boolean?): (boolean?, error?)
    local cte = by_field and "WITH closing(item_id, ended_at, field_id) AS (VALUES "
        or "WITH closing(item_id, ended_at) AS (VALUES "
    for first = 1, #rows, per do
        local params: storage.SqlParams = {}
        local tuples: { string } = {}
        for i = first, math.min(first + per - 1, #rows) do
            local row, n = rows[i], #params
            params[n + 1], params[n + 2] = row[1], row[2]
            local tuple = "($" .. (n + 1) .. ", $" .. (n + 2)
            if by_field then
                params[n + 3] = row[3]
                tuple = tuple .. ", $" .. (n + 3)
            end
            tuples[#tuples + 1] = tuple .. ")"
        end
        params[#params + 1] = board_id
        local statement = cte .. table.concat(tuples, ", ") .. ")"
        if by_field then
            statement = statement .. [[
                UPDATE kickside_work_interval AS spans SET ended_at = closing.ended_at FROM closing
                WHERE spans.ended_at IS NULL AND spans.item_id = closing.item_id AND spans.field_id = closing.field_id
                    AND spans.board_id = $]] .. #params
        else
            statement = statement .. [[
                UPDATE kickside_work_interval SET ended_at =
                    (SELECT c.ended_at FROM closing c WHERE c.item_id = kickside_work_interval.item_id)
                WHERE ended_at IS NULL AND item_id IN (SELECT item_id FROM closing) AND board_id = $]] .. #params
        end
        local err = exec(tx, statement, params)
        if err then return nil, err end
    end
    return true, nil
end

function M.close_change(tx: storage.Executor, board_id: string, item_id: string, interval: string, at: string,
    seq: integer, actor: string): (unknown?, error?)
    return tx:execute([[UPDATE kickside_work_interval SET end_seq=$1, ended_by=$2, end_value='null', ended_at=$3
            WHERE board_id=$4 AND item_id=$5 AND field_id=$6 AND ended_at IS NULL]],
            { seq, actor, at, board_id, item_id, interval })
end

return M
