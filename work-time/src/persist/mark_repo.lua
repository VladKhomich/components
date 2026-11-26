-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local M = {}

function M.lock(tx: sql.Transaction, attachment: string): (integer?, error?)
    local rows, err = tx:query([[UPDATE kickside_work_time_mark SET seq = seq WHERE attachment_id = $1 RETURNING seq]],
        { attachment })
    if err then return nil, err end
    return rows[1] and (tonumber(rows[1].seq) :: integer) or 0, nil
end

function M.set(tx: sql.Transaction, attachment: string, seq: integer): (boolean?, error?)
    local _, err = tx:execute([[INSERT INTO kickside_work_time_mark (attachment_id, seq) VALUES ($1,$2)
        ON CONFLICT (attachment_id) DO UPDATE SET seq = excluded.seq]], { attachment, seq })
    return not err or nil, err
end

function M.delete(tx: sql.Transaction, attachment: string): (boolean?, error?)
    local _, err = tx:execute("DELETE FROM kickside_work_time_mark WHERE attachment_id = $1", { attachment })
    return not err or nil, err
end

return M
