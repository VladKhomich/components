-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local types = require("types")
local input = require("input")

type LockedPosition = types.Position & { retired: boolean }
local M = {}

function M.attach(tx: sql.Transaction, position: types.Position): (boolean?, error?)
    local _, err = tx:execute([[INSERT INTO kickside_work_time_attachment (attachment_id, board_id)
        VALUES ($1,$2) ON CONFLICT (attachment_id) DO NOTHING]], { position.attachment_id, position.board_id })
    return not err or nil, err
end

function M.fence(tx: sql.Transaction, position: types.Position): (boolean?, error?)
    local row, err = tx:execute([[UPDATE kickside_work_time_attachment SET board_id = board_id
        WHERE attachment_id = $1 AND board_id = $2 AND retired_at_ms IS NULL]], { position.attachment_id, position.board_id })
    if err then return nil, err end
    if row.rows_affected == 0 then return nil, input.missing() end
    return true, nil
end

function M.lock(tx: sql.Transaction, attachment: string): (LockedPosition?, error?)
    local rows, err = tx:query([[UPDATE kickside_work_time_attachment SET board_id = board_id
        WHERE attachment_id = $1 RETURNING board_id, retired_at_ms]], { attachment })
    if err or not rows[1] then return nil, err end
    return { board_id = rows[1].board_id :: string, attachment_id = attachment, retired = rows[1].retired_at_ms ~= nil }, nil
end

function M.start_feed(tx: sql.Transaction, attachment: string): (integer?, error?)
    local rows, err = tx:query([[UPDATE kickside_work_time_attachment SET feed_epoch = feed_epoch + 1
        WHERE attachment_id = $1 RETURNING feed_epoch]], { attachment })
    if err then return nil, err end
    return tonumber(rows[1].feed_epoch) :: integer, nil
end

function M.retire(tx: sql.Transaction, attachment: string, now_ms: integer): (boolean?, error?)
    local _, err = tx:execute([[UPDATE kickside_work_time_attachment SET retired_at_ms = $1
        WHERE attachment_id = $2 AND retired_at_ms IS NULL]], { now_ms, attachment })
    return not err or nil, err
end

function M.retired(ex: sql.DB | sql.Transaction, cutoff_ms: integer, limit: integer): ({ { attachment_id: string, retired_at_ms: integer } }?, error?)
    local rows, err = ex:query([[SELECT attachment_id, retired_at_ms FROM kickside_work_time_attachment
        WHERE retired_at_ms <= $1 ORDER BY retired_at_ms, attachment_id LIMIT $2]], { cutoff_ms, limit })
    return rows :: { { attachment_id: string, retired_at_ms: integer } }?, err
end

function M.drain(tx: sql.Transaction, attachment: string): (boolean?, error?)
    local _, err = tx:execute("DELETE FROM kickside_work_time_attachment WHERE attachment_id = $1", { attachment })
    return not err or nil, err
end

return M
