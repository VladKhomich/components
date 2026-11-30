-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local input = require("input")

type Fence = { original_minutes: integer? }
local M = {}

function M.fence(tx: sql.Transaction, attachment: string, item: string): (Fence?, error?)
    local rows, err = tx:query([[UPDATE kickside_work_time_item SET item_id = item_id
        WHERE attachment_id = $1 AND item_id = $2 AND retired_at_ms IS NULL RETURNING original_minutes]],
        { attachment, item })
    if err then return nil, err end
    if not rows[1] then return nil, input.missing() end
    return { original_minutes = tonumber(rows[1].original_minutes) :: integer? }, nil
end

function M.set_estimate(tx: sql.Transaction, attachment: string, item: string, original: unknown, seq: integer, as_of: integer): (boolean?, error?)
    -- A snapshot older than a retirement cannot establish a missing fence.
    local _, err = tx:execute([[INSERT INTO kickside_work_time_item (attachment_id, item_id, original_minutes, estimate_seq, feed_epoch)
        SELECT $1, $2, $3, $4, feed_epoch FROM kickside_work_time_attachment WHERE attachment_id = $1
          AND (item_retirement_seq <= $5 OR EXISTS (
              SELECT 1 FROM kickside_work_time_item WHERE attachment_id = $1 AND item_id = $2
          ))
        ON CONFLICT (attachment_id, item_id) DO UPDATE
        SET original_minutes = excluded.original_minutes, estimate_seq = excluded.estimate_seq
        WHERE kickside_work_time_item.retired_at_ms IS NULL
          AND (kickside_work_time_item.estimate_seq IS NULL OR kickside_work_time_item.estimate_seq <= excluded.estimate_seq)]],
        { attachment, item, original or sql.NULL, seq, as_of })
    if err then return nil, err end
    local active, read_err = M.active(tx, attachment, item)
    if read_err then return nil, read_err end
    if not active then return nil, input.missing() end
    return true, nil
end

function M.active(ex: sql.DB | sql.Transaction, attachment: string, item: string): (boolean?, error?)
    local rows, err = ex:query([[SELECT retired_at_ms FROM kickside_work_time_item
        WHERE attachment_id = $1 AND item_id = $2]], { attachment, item })
    if err then return nil, err end
    return rows[1] ~= nil and rows[1].retired_at_ms == nil, nil
end

function M.original(ex: sql.Transaction, attachment: string, item: string): (integer?, error?)
    local rows, err = ex:query([[SELECT original_minutes FROM kickside_work_time_item
        WHERE attachment_id = $1 AND item_id = $2 AND retired_at_ms IS NULL]], { attachment, item })
    return rows and rows[1] and tonumber(rows[1].original_minutes) :: integer?, err
end

function M.retire(tx: sql.Transaction, attachment: string, item: string, now_ms: integer, seq: integer): (boolean?, error?)
    local _, err = tx:execute([[UPDATE kickside_work_time_item SET retired_at_ms = $1
        WHERE attachment_id = $2 AND item_id = $3 AND retired_at_ms IS NULL]], { now_ms, attachment, item })
    if err then return nil, err end
    local _, advance_err = tx:execute([[UPDATE kickside_work_time_attachment SET item_retirement_seq = $1
        WHERE attachment_id = $2 AND item_retirement_seq < $1]], { seq, attachment })
    return not advance_err or nil, advance_err
end

function M.observe(tx: sql.Transaction, attachment: string, item: string, epoch: integer?, original: unknown, seq: integer?): (boolean?, error?)
    local rows, err = tx:query([[UPDATE kickside_work_time_item
        SET feed_epoch = COALESCE($1, feed_epoch),
            original_minutes = CASE WHEN $2 >= COALESCE(estimate_seq, 0) THEN $3 ELSE original_minutes END,
            estimate_seq = CASE WHEN $2 >= COALESCE(estimate_seq, 0) THEN $2 ELSE estimate_seq END
        WHERE attachment_id = $4 AND item_id = $5 AND retired_at_ms IS NULL RETURNING estimate_seq]],
        { epoch or sql.NULL, seq or sql.NULL, original or sql.NULL, attachment, item })
    if err then return nil, err end
    return seq ~= nil and rows[1] ~= nil and tonumber(rows[1].estimate_seq) == seq, nil
end

function M.page_keys(ex: sql.Transaction, attachment: string, after: string, limit: integer): ({ { item_id: string, feed_epoch: unknown } }?, error?)
    local rows, err = ex:query([[SELECT item_id, feed_epoch FROM kickside_work_time_item
        WHERE attachment_id = $1 AND item_id > $2 ORDER BY item_id LIMIT $3]], { attachment, after, limit })
    return rows :: { { item_id: string, feed_epoch: unknown } }?, err
end

function M.retired(ex: sql.DB | sql.Transaction, cutoff_ms: integer, limit: integer): ({ { attachment_id: string, item_id: string, retired_at_ms: integer } }?, error?)
    local rows, err = ex:query([[SELECT attachment_id, item_id, retired_at_ms FROM kickside_work_time_item
        WHERE retired_at_ms <= $1 ORDER BY retired_at_ms, attachment_id, item_id LIMIT $2]], { cutoff_ms, limit })
    return rows :: { { attachment_id: string, item_id: string, retired_at_ms: integer } }?, err
end

function M.remove_keys(tx: sql.Transaction, attachment: string, limit: integer): (integer?, error?)
    local keys, err = M.page_keys(tx, attachment, "", limit)
    if err or not keys then return nil, err end
    for _, key in ipairs(keys) do
        local _, remove_err = M.drain(tx, attachment, key.item_id)
        if remove_err then return nil, remove_err end
    end
    return #keys, nil
end

function M.drain(tx: sql.Transaction, attachment: string, item: string): (boolean?, error?)
    local _, err = tx:execute("DELETE FROM kickside_work_time_item WHERE attachment_id = $1 AND item_id = $2",
        { attachment, item })
    return not err or nil, err
end

return M
