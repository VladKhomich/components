-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local codec = require("codec")
local domain = require("domain")
local storage = require("storage")

local M = {}

local LINK_ORDER = "seq, board_id, from_id, type, to_board_id, to_id"

-- links pages the source rows for an item or a target in a stable total order.
function M.page(tx: storage.Executor, board_id: string, item_id: string?, target: domain.Target?, direction: string, after: storage.LinkPosition?, limit: integer): ({ domain.Row }?, error?)
    local params: storage.SqlParams = target and { board_id, target.board, target.item } or { board_id, item_id }
    local function bind(value: unknown): string
        params[#params + 1] = value
        return "$" .. #params
    end
    local function seek(columns: string, comparison: string, position: storage.SqlParams): string
        local markers: { string } = {}
        for _, value in ipairs(position) do markers[#markers + 1] = bind(value) end
        return " AND (" .. columns .. ") " .. comparison .. " (" .. table.concat(markers, ", ") .. ")"
    end
    local function page(scope: string, order: string): string
        return "SELECT * FROM kickside_work_link WHERE " .. scope .. " ORDER BY " .. order .. " LIMIT " .. bind(limit)
    end
    if target then
        local order = "seq, from_id, type"
        local scope = "board_id = $1 AND to_board_id = $2 AND to_id = $3"
        if after then scope = scope .. seek(order, ">", { after.seq, after.from_id, after.type }) end
        return tx:query(page(scope, order), params)
    end
    local position = after and { after.seq, after.board_id, after.from_id, after.type, after.to_board_id, after.to_id }
    local outward: string?
    local inward: string?
    if direction ~= "inward" then
        local order = "seq, type, to_board_id, to_id"
        local scope = "board_id = $1 AND from_id = $2"
        if after and position then
            if after.board_id == board_id and after.from_id == item_id then
                scope = scope .. seek(order, ">", { after.seq, after.type, after.to_board_id, after.to_id })
            else
                -- Include the anchor's sequence only when this source sorts after its source.
                local seq, board, item = bind(after.seq), bind(after.board_id), bind(after.from_id)
                scope = scope .. " AND seq > CAST(" .. seq .. " AS bigint) - CASE WHEN ($1, $2) > (" .. board .. ", " .. item .. ") THEN 1 ELSE 0 END"
            end
        end
        outward = page(scope, order)
    end
    if direction ~= "outward" then
        local order = "seq, board_id, from_id, type"
        local scope = "to_board_id = $1 AND to_id = $2"
        if after and position then
            local same_target = after.to_board_id == board_id and after.to_id == item_id
            scope = scope .. seek(order, same_target and ">" or ">=", { after.seq, after.board_id, after.from_id, after.type })
            if not same_target then scope = scope .. seek(LINK_ORDER, ">", position) end
        end
        inward = page(scope, order)
    end
    if outward and inward then
        -- Each side has its own ordered seek. Commands forbid self-links, so the sides are disjoint.
        return tx:query("SELECT * FROM (SELECT * FROM (" .. outward .. ") AS outgoing UNION ALL SELECT * FROM (" .. inward
            .. ") AS incoming) AS links ORDER BY " .. LINK_ORDER .. " LIMIT " .. bind(limit), params)
    end
    return tx:query((outward or inward) :: string, params)
end

function M.exists(db: storage.Executor, board_id: string, from: string, type_id: string, to_board: string, to_id: string): (boolean, error?)
    local rows, err = db:query([[SELECT 1 AS present FROM kickside_work_link WHERE board_id = $1 AND from_id = $2 AND type = $3
        AND to_board_id = $4 AND to_id = $5]], { board_id, from, type_id, to_board, to_id })
    return rows ~= nil and rows[1] ~= nil, err
end

function M.outgoing(tx: storage.Executor, board_id: string, sources: { string }, limit: integer): ({ domain.Row }?, error?)
    local args: storage.SqlParams = { board_id }
    local marks: { string } = {}
    for i, source in ipairs(sources) do
        args[i + 1] = source
        marks[i] = "$" .. (i + 1)
    end
    args[#args + 1] = limit
    return tx:query([[SELECT from_id, type, to_board_id, to_id FROM kickside_work_link
        WHERE board_id = $1 AND from_id IN (]] .. table.concat(marks, ",") .. [[)
        ORDER BY from_id, type, to_board_id, to_id LIMIT $]] .. #args, args)
end

function M.outgoing_count(db: storage.Executor, board_id: string, item_id: string, type_id: string): (integer?, error?)
    local rows, err = db:query("SELECT COUNT(*) AS n FROM kickside_work_link WHERE board_id = $1 AND from_id = $2 AND type = $3", { board_id, item_id, type_id })
    if err then return nil, err end
    return codec.need_int(rows and rows[1], "n")
end

function M.incident(db: storage.Executor, board_id: string, type_id: string, holder: string): (integer?, error?)
    local rows, err = db:query([[SELECT COUNT(*) AS n FROM kickside_work_link WHERE board_id = $1 AND type = $2
        AND (from_id = $3 OR (to_board_id = $1 AND to_id = $3))]], { board_id, type_id, holder })
    if err then return nil, err end
    return codec.need_int(rows and rows[1], "n")
end

function M.insert(tx: storage.Executor, board_id: string, from: string, kind: string, to_board: string, to_id: string,
    at: string, seq: integer): (boolean?, error?)
    local _, err = tx:execute([[INSERT INTO kickside_work_link (board_id, from_id, type, to_board_id, to_id, at, seq)
        VALUES ($1, $2, $3, $4, $5, $6, $7) ON CONFLICT (board_id, from_id, type, to_board_id, to_id) DO NOTHING]],
        { board_id, from, kind, to_board, to_id, at, seq })
    if err then return nil, err end
    return true, nil
end

function M.delete(tx: storage.Executor, board_id: string, from: string, kind: string, to_board: string, to_id: string): (boolean?, error?)
    local _, err = tx:execute([[DELETE FROM kickside_work_link
        WHERE board_id = $1 AND from_id = $2 AND type = $3 AND to_board_id = $4 AND to_id = $5]],
        { board_id, from, kind, to_board, to_id })
    if err then return nil, err end
    return true, nil
end

function M.delete_from(tx: storage.Executor, board_id: string, item_id: string): (boolean?, error?)
    local _, err = tx:execute("DELETE FROM kickside_work_link WHERE board_id = $1 AND from_id = $2", { board_id, item_id })
    if err then return nil, err end
    return true, nil
end

function M.retarget_incoming(tx: storage.Executor, board_id: string, item_id: string, target_board: string, target_item: string): (boolean?, error?)
    local _, err = tx:execute([[INSERT INTO kickside_work_link (board_id,from_id,type,to_board_id,to_id,at,seq)
        SELECT board_id,from_id,type,$1,$2,at,seq FROM kickside_work_link WHERE to_board_id = $3 AND to_id = $4
        ON CONFLICT (board_id,from_id,type,to_board_id,to_id) DO NOTHING]],
        { target_board, target_item, board_id, item_id })
    if err then return nil, err end
    return true, nil
end

function M.delete_to(tx: storage.Executor, board_id: string, item_id: string): (boolean?, error?)
    local _, err = tx:execute("DELETE FROM kickside_work_link WHERE to_board_id = $1 AND to_id = $2", { board_id, item_id })
    if err then return nil, err end
    return true, nil
end

function M.relation_sources(ex: storage.Executor, board_id: string, item_id: string, kind: string, symmetric: boolean?, limit: integer): ({ domain.Row }?, error?)
    local reverse = symmetric and " OR (l.to_id = $2 AND l.from_id = i.item_id)" or ""
    return ex:query([[SELECT DISTINCT i.item_id FROM kickside_work_item i JOIN kickside_work_link l ON i.board_id = $1 AND l.board_id = i.board_id
        AND l.to_board_id = i.board_id AND ((l.from_id = $2 AND l.to_id = i.item_id)]] .. reverse .. [[)
        WHERE l.type = $3 AND i.life = 'live' ORDER BY i.item_id LIMIT $4]], { board_id, item_id, kind, limit })
end

function M.type_used(ex: storage.Executor, board_id: string, kind: string): (boolean, error?)
    local rows, err = ex:query("SELECT 1 FROM kickside_work_link WHERE board_id = $1 AND type = $2 ORDER BY from_id LIMIT 1", { board_id, kind })
    return rows ~= nil and rows[1] ~= nil, err
end

return M
