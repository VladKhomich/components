-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local search_text = require("search_text")
local M = {}

function M.write(input)
    local db = assert(sql.get("app:db"))
    assert(db:execute([[CREATE TABLE IF NOT EXISTS app_work_query_text
        (board_id TEXT NOT NULL, item_id TEXT NOT NULL, content TEXT NOT NULL, PRIMARY KEY (board_id, item_id))]], {}))
    local _, err = db:execute([[INSERT INTO app_work_query_text (board_id, item_id, content) VALUES ($1, $2, $3)]],
        { input.board, input.item, assert(search_text.fold(input.text)) })
    db:release()
    return not err or nil, err
end

function M.resolve(input)
    local db = assert(sql.get("app:db"))
    local rows, err = db:query([[SELECT item_id FROM app_work_query_text WHERE board_id = $1 AND content LIKE $2
        ORDER BY item_id LIMIT $3]], { input.board_id, "%" .. assert(search_text.fold(input.query)) .. "%", input.limit })
    db:release()
    if err then return nil, err end
    local ids = {}
    for i, row in ipairs(rows) do ids[i] = row.item_id end
    return { ids = ids }, nil
end

return M
