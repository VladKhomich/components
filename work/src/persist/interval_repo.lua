-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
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
        local started_at, decode_err = need(r, "started_at")
        if decode_err or started_at == nil then return nil, decode_err end

        local value_key, decode_err = need(r, "value_key")
        if decode_err or value_key == nil then return nil, decode_err end

        local start_seq, decode_err = need_int(r, "start_seq")
        if decode_err or start_seq == nil then return nil, decode_err end

        local field_id, decode_err = need(r, "field_id")
        if decode_err or field_id == nil then return nil, decode_err end

        out[#out + 1] = { field_id = field_id, start_seq = start_seq, value_key = value_key,
            started_at = started_at, ended_at = text(r.ended_at) }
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

return M
