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

function M.update(tx: sql.Transaction, attachment: string, entry: types.Entry, seq: integer): (boolean?, error?)
    local _, err = tx:execute([[UPDATE kickside_work_time_worklog SET version = $1, minutes = $2, work_date = $3,
        sprint_id = $4, note = $5, last_seq = $6 WHERE attachment_id = $7 AND entry_id = $8]],
        { entry.version, entry.minutes, entry.work_date, entry.sprint_id or sql.NULL, entry.note or sql.NULL,
            seq, attachment, entry.id })
    return not err or nil, err
end

function M.remove(tx: sql.Transaction, attachment: string, id: string): (boolean?, error?)
    local _, err = tx:execute("DELETE FROM kickside_work_time_worklog WHERE attachment_id = $1 AND entry_id = $2", { attachment, id })
    return not err or nil, err
end

function M.expired(ex: sql.DB, cutoff: string, limit: integer): ({ Key }?, error?)
    local rows, err = ex:query([[SELECT attachment_id, entry_id FROM kickside_work_time_worklog
        WHERE work_date < $1 ORDER BY work_date, attachment_id, entry_id LIMIT $2]], { cutoff, limit })
    return rows :: { Key }?, err
end

function M.oldest_date(ex: sql.DB): (string?, error?)
    local rows, err = ex:query("SELECT work_date FROM kickside_work_time_worklog ORDER BY work_date LIMIT 1")
    return (rows and rows[1] and rows[1].work_date) :: string?, err
end

function M.page_scope(ex: sql.Transaction, attachment: string, item: string?, limit: integer): ({ { entry_id: string } }?, error?)
    local args: { unknown } = item and { attachment, item, limit } or { attachment, limit }
    local where = " WHERE attachment_id = $1" .. (item and " AND item_id = $2" or "")
    local rows, err = ex:query([[SELECT entry_id FROM kickside_work_time_worklog]] .. where .. " ORDER BY work_date, entry_id LIMIT $" .. #args, args)
    return rows :: { { entry_id: string } }?, err
end

return M
