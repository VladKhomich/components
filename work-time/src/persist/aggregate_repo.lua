-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local types = require("types")

type Total = { minutes: integer, entry_count: integer, over_estimate: boolean }
local M = { Total = Total }

function M.total(tx: sql.DB | sql.Transaction, attachment: string, item: string): (Total?, error?)
    local rows, err = tx:query([[SELECT minutes, entry_count, over_estimate FROM kickside_work_time_total
        WHERE attachment_id = $1 AND item_id = $2]], { attachment, item })
    if err then return nil, err end
    local row = rows[1]
    if not row then return { minutes = 0, entry_count = 0, over_estimate = false }, nil end
    return { minutes = tonumber(row.minutes) :: integer, entry_count = tonumber(row.entry_count) :: integer,
        over_estimate = tonumber(row.over_estimate) == 1 }, nil
end

function M.items(ex: sql.DB | sql.Transaction, attachment: string, ids: { string }): ({ [string]: Total }?, error?)
    local totals: { [string]: Total } = {}
    if #ids == 0 then return totals, nil end
    local args: { string } = { attachment }
    local slots: { string } = {}
    for i, id in ipairs(ids) do
        args[i + 1], slots[i] = id, "$" .. tostring(i + 1)
    end
    local rows, err = ex:query([[SELECT item_id, minutes, entry_count, over_estimate FROM kickside_work_time_total
        WHERE attachment_id = $1 AND item_id IN (]] .. table.concat(slots, ",") .. ")", args)
    if err then return nil, err end
    for _, row in ipairs(rows) do
        totals[row.item_id :: string] = { minutes = tonumber(row.minutes) :: integer,
            entry_count = tonumber(row.entry_count) :: integer, over_estimate = tonumber(row.over_estimate) == 1 }
    end
    return totals, nil
end

function M.scope_revision(ex: sql.DB | sql.Transaction, attachment: string): (integer?, error?)
    local rows, err = ex:query([[SELECT scope_revision FROM kickside_work_time_attachment
        WHERE attachment_id = $1 AND retired_at_ms IS NULL]], { attachment })
    if err then return nil, err end
    return rows[1] and (tonumber(rows[1].scope_revision) :: integer) or nil, nil
end

function M.scope_page(ex: sql.DB | sql.Transaction, attachment: string, after: string, limit: integer):
    ({ { item_id: string, minutes: integer, over_estimate: integer } }?, error?)
    local rows, err = ex:query([[SELECT item_id, minutes, over_estimate FROM kickside_work_time_total
        WHERE attachment_id = $1 AND item_id > $2 ORDER BY item_id LIMIT $3]], { attachment, after, limit })
    if err then return nil, err end
    local out: { { item_id: string, minutes: integer, over_estimate: integer } } = {}
    for i, row in ipairs(rows) do
        out[i] = { item_id = row.item_id :: string, minutes = tonumber(row.minutes) :: integer,
            over_estimate = tonumber(row.over_estimate) :: integer }
    end
    return out, nil
end

function M.replace_total(tx: sql.Transaction, position: types.Position, item: string, total: Total): (boolean?, error?)
    local _, revision_err = tx:execute([[UPDATE kickside_work_time_attachment
        SET scope_revision = scope_revision + 1 WHERE attachment_id = $1]], { position.attachment_id })
    if revision_err then return nil, revision_err end
    if total.entry_count == 0 then
        local _, err = tx:execute("DELETE FROM kickside_work_time_total WHERE attachment_id = $1 AND item_id = $2", { position.attachment_id, item })
        return not err or nil, err
    end
    local _, err = tx:execute([[INSERT INTO kickside_work_time_total (attachment_id, board_id, item_id, minutes, entry_count, over_estimate)
        VALUES ($1,$2,$3,$4,$5,$6) ON CONFLICT (attachment_id, item_id) DO UPDATE
        SET minutes = excluded.minutes, entry_count = excluded.entry_count, over_estimate = excluded.over_estimate]],
        { position.attachment_id, position.board_id, item, total.minutes, total.entry_count, total.over_estimate and 1 or 0 })
    return not err or nil, err
end

function M.add_daily(tx: sql.Transaction, attachment: string, entry: types.Entry): (boolean?, error?)
    local _, err = tx:execute([[INSERT INTO kickside_work_time_daily (attachment_id, item_id, work_date, person_id, sprint_id, minutes, entry_count)
        VALUES ($1,$2,$3,$4,$5,$6,1) ON CONFLICT (attachment_id, item_id, work_date, person_id, sprint_id) DO UPDATE
        SET minutes = kickside_work_time_daily.minutes + excluded.minutes, entry_count = kickside_work_time_daily.entry_count + 1]],
        { attachment, entry.item_id, entry.work_date, entry.person_id, entry.sprint_id or "", entry.minutes })
    return not err or nil, err
end

function M.remove_daily(tx: sql.Transaction, attachment: string, entry: types.Entry): (boolean?, error?)
    local key = { attachment, entry.item_id, entry.work_date, entry.person_id, entry.sprint_id or "" }
    local where = " WHERE attachment_id = $1 AND item_id = $2 AND work_date = $3 AND person_id = $4 AND sprint_id = $5"
    local deleted, err = tx:execute("DELETE FROM kickside_work_time_daily" .. where .. " AND entry_count = 1", key)
    if err then return nil, err end
    if deleted.rows_affected == 1 then return true, nil end
    local updated, update_err = tx:execute([[UPDATE kickside_work_time_daily SET minutes = minutes - $1, entry_count = entry_count - 1
        WHERE attachment_id = $2 AND item_id = $3 AND work_date = $4 AND person_id = $5 AND sprint_id = $6]],
        { entry.minutes, attachment, entry.item_id, entry.work_date, entry.person_id, entry.sprint_id or "" })
    if update_err then return nil, update_err end
    if updated.rows_affected ~= 1 then
        return nil, errors.new({ kind = errors.INTERNAL, message = "Worklog daily subtotal is missing",
            details = { code = "worklog_daily_missing" } })
    end
    return true, nil
end

return M
