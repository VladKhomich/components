-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local db = require("db")
local work = require("work")

local M = {}
local PAGE = 200

function M.attach(ex: db.Executor, id: string, board: string): (boolean?, error?)
    local result, err = ex:execute([[INSERT INTO example_shelf_attachment (attachment_id, board_id, active)
        VALUES ($1, $2, TRUE) ON CONFLICT (attachment_id) DO NOTHING]], { id, board })
    return result ~= nil or nil, err
end

function M.detach(ex: db.Executor, id: string): (boolean?, error?)
    local result, err = ex:execute("UPDATE example_shelf_attachment SET active=FALSE WHERE attachment_id=$1", { id })
    return result ~= nil or nil, err
end

function M.lock(ex: db.Executor, id: string): ({ active: boolean }?, error?)
    local rows, err = ex:query([[UPDATE example_shelf_attachment SET active=active WHERE attachment_id=$1
        RETURNING CASE WHEN active THEN 1 ELSE 0 END AS is_active]], { id })
    if err or not rows or not rows[1] then return nil, err end
    return { active = tonumber(rows[1].is_active) == 1 }, nil
end

function M.record(ex: db.Executor, id: string, item: string, shelved: boolean): (boolean?, error?)
    local statement = shelved and [[INSERT INTO example_shelf_item (attachment_id, item_id) VALUES ($1, $2)
        ON CONFLICT (attachment_id, item_id) DO NOTHING]] or
        "DELETE FROM example_shelf_item WHERE attachment_id=$1 AND item_id=$2"
    local result, err = ex:execute(statement, { id, item })
    return result ~= nil or nil, err
end

function M.drain(ex: db.Executor, id: string): (boolean?, error?)
    local result, err = ex:execute([[DELETE FROM example_shelf_item WHERE attachment_id=$1 AND item_id IN (
        SELECT item_id FROM example_shelf_item WHERE attachment_id=$1 ORDER BY item_id LIMIT $2)]], { id, PAGE })
    if not result then return nil, err end
    return result.rows_affected < PAGE, nil
end

function M.remove_attachment(ex: db.Executor, id: string): (boolean?, error?)
    local result, err = ex:execute("DELETE FROM example_shelf_attachment WHERE attachment_id=$1", { id })
    return result ~= nil or nil, err
end

function M.match(ex: db.Executor, board: string, after: string, limit: integer): (work.ScopeResult?, error?)
    local rows, err = ex:query([[SELECT i.item_id FROM example_shelf_attachment a
        JOIN example_shelf_item i ON i.attachment_id=a.attachment_id
        WHERE a.board_id=$1 AND a.active=TRUE AND i.item_id>$2 ORDER BY i.item_id LIMIT $3]], { board, after, limit + 1 })
    if not rows then return nil, err end
    local ids: { string } = table.create(1, 0)
    for i = 1, math.min(#rows, limit) do ids[i] = rows[i].item_id :: string end
    return { ids = ids, after = rows[limit + 1] and ids[limit] or nil }, nil
end

return M
