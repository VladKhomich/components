-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local types = require("types")
local input = require("input")

type Key = { attachment_id: string, entry_id: string }
type StoredEntry = types.Entry & { last_seq: integer }
local M = {}

function M.get(tx: sql.DB | sql.Transaction, position: types.Position, id: string, cutoff: string?): (StoredEntry?, error?)
    local args = { position.attachment_id, id, position.board_id }
    if cutoff then args[4] = cutoff end
    local rows, err = tx:query([[SELECT entry_id, item_id, person_id, version, minutes, work_date, sprint_id, note, last_seq
        FROM kickside_work_time_worklog WHERE attachment_id = $1 AND entry_id = $2 AND board_id = $3]]
        .. (cutoff and " AND work_date < $4" or ""), args)
    if err then return nil, err end
    local row = rows[1]
    if not row then
        if cutoff then return nil, nil end
        return nil, input.missing()
    end
    return { id = row.entry_id :: string, item_id = row.item_id :: string, person_id = row.person_id :: string,
        version = tonumber(row.version) :: integer, minutes = tonumber(row.minutes) :: integer,
        work_date = row.work_date :: string, sprint_id = row.sprint_id :: string?, note = row.note :: string?,
        last_seq = tonumber(row.last_seq) :: integer }, nil
end

function M.receipt(tx: sql.Transaction, attachment: string, person: string, key: string, today: string): (types.Receipt?, error?)
    local rows, err = tx:query([[SELECT entry_id, item_id, creation_version, request_hash FROM kickside_work_time_receipt
        WHERE attachment_id = $1 AND person_id = $2 AND request_key = $3 AND (expires_on IS NULL OR expires_on >= $4)]],
        { attachment, person, key, today })
    if err or not rows[1] then return nil, err end
    local row = rows[1]
    return { id = row.entry_id :: string, hash = row.request_hash :: string,
        item_id = row.item_id :: string, version = tonumber(row.creation_version) :: integer }, nil
end

function M.insert_row(tx: sql.Transaction, position: types.Position, entry: types.Entry,
    digest: string, created_on: string, seq: integer): (boolean?, error?)
    local result, err = tx:execute([[INSERT INTO kickside_work_time_worklog
        (attachment_id, board_id, item_id, person_id, entry_id, version, minutes, work_date, sprint_id, note,
         request_hash, created_on, last_seq)
        VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13) ON CONFLICT (attachment_id, entry_id) DO NOTHING]],
        { position.attachment_id, position.board_id, entry.item_id, entry.person_id, entry.id, entry.version, entry.minutes,
            entry.work_date, entry.sprint_id or sql.NULL, entry.note or sql.NULL, digest, created_on, seq })
    if err then return nil, err end
    return result.rows_affected == 1, nil
end

function M.insert(tx: sql.Transaction, position: types.Position, entry: types.Entry, key: string, digest: string, today: string): (boolean?, error?)
    local inserted, err = M.insert_row(tx, position, entry, digest, today, 0)
    if err then return nil, err end
    if not inserted then
        return nil, errors.new({ kind = errors.CONFLICT, message = "Worklog ID already exists",
            details = { code = "worklog_id_conflict" } })
    end
    -- An expired explicit-delete receipt can still await the retention sweep.
    local _, receipt_err = tx:execute([[INSERT INTO kickside_work_time_receipt
        (attachment_id, person_id, request_key, request_hash, item_id, entry_id, creation_version, created_on)
        VALUES ($1,$2,$3,$4,$5,$6,$7,$8)
        ON CONFLICT (attachment_id, person_id, request_key) DO UPDATE SET request_hash = excluded.request_hash,
        item_id = excluded.item_id, entry_id = excluded.entry_id, creation_version = excluded.creation_version,
        created_on = excluded.created_on, expires_on = NULL]],
        { position.attachment_id, entry.person_id, key, digest, entry.item_id, entry.id, entry.version, today })
    return not receipt_err or nil, receipt_err
end

function M.update(tx: sql.Transaction, attachment: string, entry: types.Entry, seq: integer?): (boolean?, error?)
    local _, err = tx:execute([[UPDATE kickside_work_time_worklog SET version = $1, minutes = $2, work_date = $3,
        sprint_id = $4, note = $5, last_seq = COALESCE($6, last_seq) WHERE attachment_id = $7 AND entry_id = $8]],
        { entry.version, entry.minutes, entry.work_date, entry.sprint_id or sql.NULL, entry.note or sql.NULL,
            seq or sql.NULL, attachment, entry.id })
    return not err or nil, err
end

function M.remove(tx: sql.Transaction, attachment: string, id: string): (boolean?, error?)
    local _, err = tx:execute("DELETE FROM kickside_work_time_worklog WHERE attachment_id = $1 AND entry_id = $2", { attachment, id })
    return not err or nil, err
end

function M.receipt_created(tx: sql.Transaction, attachment: string, id: string): (string?, error?)
    local result, err = tx:query([[SELECT created_on FROM kickside_work_time_receipt
        WHERE attachment_id = $1 AND entry_id = $2]], { attachment, id })
    if err then return nil, err end
    if not result[1] then
        return nil, errors.new({ kind = errors.INTERNAL, message = "Worklog creation receipt is missing",
            details = { code = "worklog_receipt_missing" } })
    end
    return result[1].created_on :: string, nil
end

function M.expire_receipt(tx: sql.Transaction, attachment: string, id: string, deadline: string, today: string): (boolean?, error?)
    if deadline < today then
        local _, err = tx:execute("DELETE FROM kickside_work_time_receipt WHERE attachment_id = $1 AND entry_id = $2", { attachment, id })
        return not err or nil, err
    end
    local _, err = tx:execute("UPDATE kickside_work_time_receipt SET expires_on = $1 WHERE attachment_id = $2 AND entry_id = $3",
        { deadline, attachment, id })
    return not err or nil, err
end

function M.delete_receipt(tx: sql.Transaction, attachment: string, id: string, cutoff: string?): (integer?, error?)
    local args = { attachment, id }
    if cutoff then args[3] = cutoff end
    local result, err = tx:execute([[DELETE FROM kickside_work_time_receipt
        WHERE attachment_id = $1 AND entry_id = $2]] .. (cutoff and " AND expires_on < $3" or ""), args)
    return result and result.rows_affected, err
end

function M.expired(ex: sql.DB, cutoff: string, limit: integer, receipts: boolean): ({ Key }?, error?)
    local table_name = receipts and "kickside_work_time_receipt" or "kickside_work_time_worklog"
    local date_column = receipts and "expires_on" or "work_date"
    local rows, err = ex:query("SELECT attachment_id, entry_id FROM " .. table_name .. " WHERE " .. date_column
        .. " < $1 ORDER BY " .. date_column .. ", attachment_id, entry_id LIMIT $2", { cutoff, limit })
    return rows :: { Key }?, err
end

function M.oldest_date(ex: sql.DB, receipts: boolean): (string?, error?)
    local table_name = receipts and "kickside_work_time_receipt" or "kickside_work_time_worklog"
    local date_column = receipts and "expires_on" or "work_date"
    local rows, err = ex:query("SELECT " .. date_column .. " AS day FROM " .. table_name
        .. " WHERE " .. date_column .. " IS NOT NULL ORDER BY " .. date_column .. " LIMIT 1")
    return (rows and rows[1] and rows[1].day) :: string?, err
end

function M.page_scope(ex: sql.Transaction, attachment: string, item: string?, limit: integer, receipts: boolean): ({ { entry_id: string } }?, error?)
    local args: { unknown } = item and { attachment, item, limit } or { attachment, limit }
    local where = " WHERE attachment_id = $1" .. (item and " AND item_id = $2" or "")
    local table_name = receipts and "kickside_work_time_receipt" or "kickside_work_time_worklog"
    local order = receipts and "item_id, entry_id" or "work_date, entry_id"
    local rows, err = ex:query("SELECT entry_id FROM " .. table_name .. where .. " ORDER BY " .. order .. " LIMIT $" .. #args, args)
    return rows :: { { entry_id: string } }?, err
end

return M
