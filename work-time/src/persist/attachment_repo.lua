-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local types = require("types")
local input = require("input")

type LockedPosition = types.Position & { retired: boolean }
local M = {}

-- Take the attachment fence as the first statement in a writer transaction.
-- Teardown and item retirement use the same attachment then item lock order.
function M.fence(tx: sql.Transaction, position: types.Position): (boolean?, error?)
    local row, err = tx:execute([[INSERT INTO kickside_work_time_attachment (attachment_id, board_id) VALUES ($1,$2)
        ON CONFLICT (attachment_id) DO UPDATE SET board_id = excluded.board_id
        WHERE kickside_work_time_attachment.board_id = excluded.board_id AND kickside_work_time_attachment.retired_at_ms IS NULL]],
        { position.attachment_id, position.board_id })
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

function M.retire(tx: sql.Transaction, attachment: string, board: string, now_ms: integer): (boolean?, error?)
    local _, err = tx:execute([[INSERT INTO kickside_work_time_attachment (attachment_id, board_id, retired_at_ms)
        VALUES ($1,$2,$3) ON CONFLICT (attachment_id) DO UPDATE SET retired_at_ms = excluded.retired_at_ms
        WHERE kickside_work_time_attachment.board_id = excluded.board_id AND kickside_work_time_attachment.retired_at_ms IS NULL]],
        { attachment, board, now_ms })
    return not err or nil, err
end

function M.retired(ex: sql.DB, limit: integer): ({ { attachment_id: string } }?, error?)
    local rows, err = ex:query([[SELECT attachment_id FROM kickside_work_time_attachment
        WHERE retired_at_ms IS NOT NULL AND drained = 0 ORDER BY retired_at_ms, attachment_id LIMIT $1]], { limit })
    return rows :: { { attachment_id: string } }?, err
end

function M.drain(tx: sql.Transaction, attachment: string): (boolean?, error?)
    local _, err = tx:execute("UPDATE kickside_work_time_attachment SET drained = 1 WHERE attachment_id = $1", { attachment })
    return not err or nil, err
end

return M
