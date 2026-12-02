-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local types = require("types")
local input = require("input")

local M = {}
local DELETE_BATCH = 50
local PAGE_KEYS = {
    { table_name = "kickside_work_time_worklog", key = "attachment_id, entry_id" },
    { table_name = "kickside_work_time_daily", key = "attachment_id, item_id, work_date, person_id, sprint_id" },
    { table_name = "kickside_work_time_total", key = "attachment_id, item_id" },
    { table_name = "kickside_work_time_item", key = "attachment_id, item_id" },
}

function M.attach(tx: sql.Transaction, position: types.Position): (boolean?, error?)
    local _, err = tx:execute([[INSERT INTO kickside_work_time_attachment (attachment_id, board_id)
        VALUES ($1,$2) ON CONFLICT (attachment_id) DO NOTHING]], { position.attachment_id, position.board_id })
    return not err or nil, err
end

function M.fence(tx: sql.Transaction, position: types.Position): (boolean?, error?)
    local row, err = tx:execute([[UPDATE kickside_work_time_attachment SET board_id = board_id
        WHERE attachment_id = $1 AND board_id = $2]], { position.attachment_id, position.board_id })
    if err then return nil, err end
    if row.rows_affected == 0 then return nil, input.missing() end
    return true, nil
end

function M.lock(tx: sql.Transaction, attachment: string): (types.Position?, error?)
    local rows, err = tx:query([[UPDATE kickside_work_time_attachment SET board_id = board_id
        WHERE attachment_id = $1 RETURNING board_id]], { attachment })
    if err or not rows[1] then return nil, err end
    return { board_id = rows[1].board_id :: string, attachment_id = attachment }, nil
end

function M.start_feed(tx: sql.Transaction, attachment: string): (integer?, error?)
    local rows, err = tx:query([[UPDATE kickside_work_time_attachment SET feed_epoch = feed_epoch + 1
        WHERE attachment_id = $1 RETURNING feed_epoch]], { attachment })
    if err then return nil, err end
    return tonumber(rows[1].feed_epoch) :: integer, nil
end

function M.delete_page(tx: sql.Transaction, attachment: string): (boolean?, error?)
    for _, rows in ipairs(PAGE_KEYS) do
        local deleted, err = tx:execute("DELETE FROM " .. rows.table_name .. " WHERE (" .. rows.key .. ") IN (SELECT "
            .. rows.key .. " FROM " .. rows.table_name .. " WHERE attachment_id = $1 ORDER BY " .. rows.key .. " LIMIT $2)",
            { attachment, DELETE_BATCH })
        if err then return nil, err end
        if deleted.rows_affected == DELETE_BATCH then return false, nil end
    end
    return true, nil
end

function M.drain(tx: sql.Transaction, attachment: string): (boolean?, error?)
    local _, err = tx:execute("DELETE FROM kickside_work_time_attachment WHERE attachment_id = $1", { attachment })
    return not err or nil, err
end

return M
