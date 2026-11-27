-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local codec = require("codec")
local storage = require("storage")
local tables = require("tables")
local types = require("types")

local need, need_int = codec.need, codec.need_int

local M = {}

local function state_count(db: storage.Executor, board_id: string, state: string, maximum: integer): (integer?, error?)
    if maximum <= 0 then return 0, nil end
    local names = tables.names(board_id)
    local rows, err = db:query("SELECT (SELECT COUNT(*) FROM (SELECT 1 FROM " .. names.item
        .. " WHERE life = 'live' AND state = $1 ORDER BY item_id LIMIT $2) root)"
        .. " + (SELECT COUNT(*) FROM (SELECT 1 FROM " .. names.set
        .. " WHERE col = $3 ORDER BY value_key, item_id LIMIT $2) regional) AS n",
        { state, maximum, tables.region_column("live", state) })
    if err then return nil, err end
    return codec.need_int(rows and rows[1] or {}, "n")
end

function M.exceeds_wip(db: storage.Executor, board_id: string, state: string, limit: integer, delta: integer): (boolean, error?)
    local count, err = state_count(db, board_id, state, limit - delta + 1)
    if err or count == nil then return false, err end
    return count + delta > limit, nil
end

function M.has_items(db: storage.Executor, board_id: string): (boolean, error?)
    local rows, err = db:query("SELECT 1 FROM " .. tables.names(board_id).item .. " ORDER BY item_id LIMIT 1", {})
    return rows ~= nil and #rows > 0, err
end

function M.state_usage(db: storage.Executor, board_id: string, targets: { types.StateUsageTarget }): ({ [string]: { [string]: integer } }?, error?)
    local usage: { [string]: { [string]: integer } } = {}
    if #targets == 0 then return usage, nil end
    local names = tables.names(board_id)
    local tuples: { string } = {}
    local params: storage.SqlParams = {}
    for i, target in ipairs(targets) do
        local before = #params
        params[before + 1] = target.item_type
        params[before + 2] = target.state
        params[before + 3] = tables.region_column("live", target.state)
        params[before + 4] = tables.region_column("trashed", target.state)
        tuples[i] = string.format("($%d, $%d, $%d, $%d)", before + 1, before + 2, before + 3, before + 4)
    end
    -- Index order keeps exact counts on the matching range even for common states.
    local rows, err = db:query("WITH affected(item_type, state, live_col, trashed_col) AS (VALUES " .. table.concat(tuples, ", ")
        .. ") SELECT a.item_type, a.state, (SELECT COUNT(*) FROM (SELECT 1 FROM " .. names.item
        .. " WHERE type = a.item_type AND state = a.state ORDER BY item_id) root)"
        .. " + (SELECT COUNT(*) FROM (SELECT 1 FROM " .. names.set
        .. " WHERE col = a.live_col AND value_key = a.item_type ORDER BY item_id) live)"
        .. " + (SELECT COUNT(*) FROM (SELECT 1 FROM " .. names.set
        .. " WHERE col = a.trashed_col AND value_key = a.item_type ORDER BY item_id) trashed) AS n FROM affected a", params)
    if err then return nil, errors.wrap(err, "state usage read failed") end
    for _, row in ipairs(rows or {}) do
        local item_type, terr = need(row, "item_type")
        if terr or item_type == nil then return nil, terr end
        local state, serr = need(row, "state")
        if serr or state == nil then return nil, serr end
        local n, nerr = need_int(row, "n")
        if nerr or n == nil then return nil, nerr end
        if not usage[item_type] then usage[item_type] = {} end
        usage[item_type][state] = n
    end
    return usage, nil
end

function M.type_used(db: storage.Executor, board_id: string, item_type: string): (boolean, error?)
    local rows, err = db:query("SELECT 1 FROM " .. tables.names(board_id).item .. " WHERE type = $1 ORDER BY state, item_id LIMIT 1", { item_type })
    return rows ~= nil and #rows > 0, err
end

function M.page_type_state(db: storage.Executor, board_id: string, item_type: string, state: string, after: string, limit: integer): ({ types.Row }?, error?)
    return db:query("SELECT state, item_id FROM " .. tables.names(board_id).item
        .. " WHERE type = $1 AND (state, item_id) > ($2, $3) ORDER BY state, item_id LIMIT $4", { item_type, state, after, limit })
end

function M.board_counts(db: storage.Executor, filters: { { board_id: string, condition: types.Condition } }): ({ types.Row }?, error?)
    if #filters == 0 then return {}, nil end
    local statements: { string } = {}
    local args: { unknown } = {}
    for _, filter in ipairs(filters) do
        local id, condition = filter.board_id, filter.condition
        statements[#statements + 1] = [[SELECT ? AS board_id,
            (SELECT digest FROM kickside_work_board WHERE board_id = ?) AS digest,
            COUNT(CASE WHEN i.life = 'live' THEN 1 END) AS item_count,
            COUNT(CASE WHEN i.life = 'live' AND i.category NOT IN ('completed','canceled') THEN 1 END) AS open_count,
            COUNT(CASE WHEN i.life = 'live' AND i.category = 'completed' THEN 1 END) AS completed_count,
            COUNT(CASE WHEN i.life = 'trashed' THEN 1 END) AS trashed_count
            FROM ]] .. tables.names(id).item .. [[ i JOIN kickside_work_item r ON r.board_id = ? AND r.item_id = i.item_id
            WHERE (]] .. condition.sql .. ")"
        args[#args + 1] = id
        args[#args + 1] = id
        args[#args + 1] = id
        for _, value in ipairs(condition.args) do args[#args + 1] = value end
    end
    local n = 0
    local statement = table.concat(statements, " UNION ALL "):gsub("%?", function(): string n = n + 1; return "$" .. n end)
    return db:query(statement, args)
end

return M
