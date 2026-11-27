-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local codec = require("codec")
local domain = require("domain")
local query_sql = require("query_sql")
local rules = require("rules")
local storage = require("storage")
local values = require("values")

local M = {}

-- Point conditions read canonical documents while an index rebuild is pending.
function M.permits(tx: storage.Executor, board: domain.Board, id: string): (boolean, error?)
    if not board.compiled.visibility then return true, nil end
    local condition, cerr = query_sql.item_visibility(board)
    if cerr or not condition then return false, cerr end
    local args: { unknown } = { board.board_id, id }
    for _, value in ipairs(condition.args) do args[#args + 1] = value end
    local statement = "SELECT 1 AS allowed FROM kickside_work_item r WHERE r.board_id = ? AND r.item_id = ? AND " .. condition.sql
    local n = 0
    statement = statement:gsub("%?", function(): string n = n + 1; return "$" .. n end)
    local rows, err = tx:query(statement, args)
    return rows ~= nil and rows[1] ~= nil, err
end

-- Durable visibility versions let a feed retract an item it previously exposed.
function M.record(tx: storage.Executor, board: domain.Board, item: domain.Item): (boolean?, error?)
    local doc: domain.Document = {}
    local rule = board.compiled.visibility
    if not rule then return true, nil end
    local fields: { [string]: boolean } = { [rule.field] = true }
    for _, level in ipairs(rule.levels) do
        for _, holder in ipairs(level.holders) do if holder.field then fields[holder.field] = true end end
    end
    for code in pairs(fields) do
        local key = tostring(board.model.fields[code].id)
        doc[key] = item.document[key]
    end
    local encoded = values.canonical(doc)
    local previous, perr = tx:query("SELECT document FROM kickside_work_visibility WHERE board_id = $1 AND item_id = $2 ORDER BY seq DESC LIMIT 1", { board.board_id, item.item_id })
    if perr then return nil, perr end
    if previous and previous[1] then
        local document, derr = codec.stored(previous[1].document, {} :: domain.Document)
        if derr then return nil, derr end
        if values.canonical(document) == encoded then return true, nil end
    end
    local _, err = tx:execute("INSERT INTO kickside_work_visibility (board_id, item_id, seq, document, at) VALUES ($1,$2,$3,$4,$5) ON CONFLICT (board_id, item_id, seq) DO UPDATE SET document = excluded.document, at = excluded.at",
        { board.board_id, item.item_id, item.updated_seq, encoded, item.updated_at })
    if err then return nil, err end
    return true, nil
end

function M.previous(tx: sql.DB | storage.Executor, board: domain.Board, item: domain.Item, seq: integer): (boolean, error?)
    if seq == 0 or item.created_seq > seq then return false, nil end
    if not board.compiled.visibility then return true, nil end
    local rows, err = tx:query("SELECT document FROM kickside_work_visibility WHERE board_id = $1 AND item_id = $2 AND seq <= $3 ORDER BY seq DESC LIMIT 1", { board.board_id, item.item_id, seq })
    if err then return false, err end
    if not rows or not rows[1] then return false, nil end
    local decoded_1, decode_err = codec.stored(rows[1].document, {} :: domain.Document)
    if decode_err then return false, decode_err end
    local decoded_1 = decoded_1 :: domain.Document
    return rules.visible(board, decoded_1), nil
end

return M
