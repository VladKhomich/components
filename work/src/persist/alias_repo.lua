-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local codec = require("codec")
local identifiers = require("identifiers")
local item_repo = require("item_repo")
local storage = require("storage")
local types = require("types")

local M = {}

-- Scope the key's origin before following its move aliases to the current item.
function M.resolve_key(db: storage.Executor, key: string, board_id: string?): (types.Item?, error?)
    local prefix, number = identifiers.parse_key(key)
    if not prefix or not number then return nil, nil end
    local params: storage.SqlParams = { prefix, number }
    if board_id then params[3] = board_id end
    local rows, err = db:query([[SELECT i.* FROM kickside_work_prefix p JOIN kickside_work_item i ON i.board_id = p.board_id
        WHERE p.prefix = $1 AND i.number = $2]] .. (board_id and " AND p.board_id = $3" or ""), params)
    if err then return nil, errors.wrap(err, "item read failed") end
    local row = rows and rows[1]
    local item: types.Item? = nil
    if row then
        local decoded, derr = codec.item(row)
        if derr then return nil, derr end
        item = decoded
    else
        local params: storage.SqlParams = { key:upper() }
        if board_id then params[2] = board_id end
        local aliases, aerr = db:query("SELECT to_board_id,to_item_id FROM kickside_work_key_alias WHERE key = $1"
            .. (board_id and " AND board_id = $2" or ""), params)
        if aerr then return nil, aerr end
        if aliases and aliases[1] then
            local decoded, derr = item_repo.get(db, aliases[1].to_board_id :: string, aliases[1].to_item_id :: string)
            if derr then return nil, derr end
            item = decoded
        end
    end
    if not item then return nil, nil end
    local target, err = M.endpoint(db, { board = item.board_id, item = item.item_id })
    if err or not target then return nil, err end
    if target.board == item.board_id and target.item == item.item_id then return item, nil end
    return item_repo.get(db, target.board, target.item)
end

-- endpoint follows retained move aliases without depending on intermediate tombstones.
local MAX_ALIAS_HOPS = 32

function M.endpoint(db: storage.Executor, target: types.Target): (types.Target?, error?)
    local current = target
    local seen: { [string]: boolean } = {}
    for _ = 0, MAX_ALIAS_HOPS do
        local locator = current.board .. "/" .. current.item
        if seen[locator] then return nil, errors.new({ kind = errors.INTERNAL, message = "key aliases contain a cycle", details = { code = "key_alias_cycle" } }) end
        seen[locator] = true
        local aliases, err = db:query([[SELECT to_board_id,to_item_id FROM kickside_work_key_alias
            WHERE board_id = $1 AND item_id = $2 ORDER BY key LIMIT 1]], { current.board, current.item })
        if err then return nil, err end
        if not aliases or not aliases[1] then return current, nil end
        current = { board = aliases[1].to_board_id :: string, item = aliases[1].to_item_id :: string }
    end
    return nil, errors.new({ kind = errors.CONFLICT, message = "move alias chain exceeds " .. MAX_ALIAS_HOPS .. " redirects",
        details = { code = "key_alias_hop_limit" } })
end

function M.redirect(tx: storage.Executor, board_id: string, item_id: string, target: types.Target): (unknown?, error?)
    return tx:execute([[UPDATE kickside_work_key_alias SET to_board_id = $1, to_item_id = $2
        WHERE to_board_id = $3 AND to_item_id = $4]], { target.board, target.item, board_id, item_id })
end

function M.insert(tx: storage.Executor, board_id: string, key: string, item_id: string, target: types.Target, at: string?): (unknown?, error?)
    return tx:execute([[INSERT INTO kickside_work_key_alias (board_id,key,item_id,to_board_id,to_item_id,at)
        VALUES ($1,$2,$3,$4,$5,$6)]], { board_id, key, item_id, target.board, target.item, at })
end

return M
