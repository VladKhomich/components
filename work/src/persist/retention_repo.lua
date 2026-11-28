-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_repo = require("board_repo")
local local_types = require("local_types")
-- Board cleanup uses one shared row budget and removes the board shell last.
local sql = require("sql")
local codec = require("codec")
local generated = require("generated")
local time = require("time")
local domain = require("domain")
local operation_expiry = require("operation_expiry")
local M = {}

type Eligibility = { due: boolean, deadline_ms: integer? }


local TABLES: { local_types.OwnedTable } = {
    { name = "kickside_work_board_meta", keys = "board_id" },
    { name = "kickside_work_stage_run", keys = "item_id, visit, attempt" },
    { name = "kickside_work_approval", keys = "item_id, visit, actor" },
    { name = "kickside_work_receipt", keys = "command_key" },
    { name = "kickside_work_visibility", keys = "item_id, seq" },
    { name = "kickside_work_plugin", keys = "plugin" },
    { name = "kickside_work_job", keys = "job_id" },
    { name = "kickside_work_operation", keys = "operation_id" },
    { name = "kickside_work_key_alias", keys = "key", order = "at, key" },
    { name = "kickside_work_comment", keys = "comment_id" },
    { name = "kickside_work_change", keys = "seq, n" },
    { name = "kickside_work_interval", keys = "item_id, field_id, start_seq" },
    { name = "kickside_work_link", keys = "from_id, type, to_board_id, to_id" },
    { name = "kickside_work_field_usage", keys = "field_id" },
    { name = "kickside_work_item", keys = "item_id" },
    { name = "kickside_work_generation", keys = "generation" },
}

-- page deletes at most limit rows identified by their complete primary key.
function M.page(tx: sql.DB | sql.Transaction, name: string, keys: string, where: string, args: local_types.SqlParams, limit: integer, order: string?): (integer?, boolean?, error?)
    if limit<=0 then return 0,true,nil end
    local params: local_types.SqlParams = {}
    for i, value in ipairs(args) do params[i] = value end
    params[#params + 1] = limit
    local selection = "SELECT " .. keys .. " FROM " .. name .. " WHERE " .. where .. " ORDER BY " .. (order or keys) .. " LIMIT $" .. #params
    local rows, err = tx:query(selection, params)
    if err then return nil, nil, err end
    local n = #(rows or {})
    if n > 0 then
        local _, derr = tx:execute("DELETE FROM " .. name .. " WHERE " .. where .. " AND (" .. keys .. ") IN (" .. selection .. ")", params)
        if derr then return nil, nil, derr end
    end
    return n, n == limit, nil
end


function M.delete_board(tx: sql.Transaction, dialect: string, board_id: string, bound: integer): (local_types.Cleanup?, error?)
    local board, berr = board_repo.get(tx, board_id, dialect)
    if berr then return nil, berr end
    local incoming, incoming_more, incoming_err = M.page(tx, "kickside_work_link",
        "board_id, from_id, type, to_board_id, to_id", "to_board_id = $1", { board_id }, bound,
        "to_id, board_id, from_id, type")
    if incoming_err or not incoming then return nil, incoming_err end
    if incoming_more then return { success = false, needs_continue = true, deleted = incoming }, nil end
    local left = bound - incoming
    local owned: { local_types.OwnedTable } = {}
    local names = generated.names(board_id)
    if board then
        owned[#owned + 1] = { name = names.set, keys = "item_id, col, value_key" }
        owned[#owned + 1] = { name = names.item, keys = "item_id" }
    end
    for _, entry in ipairs(TABLES) do owned[#owned + 1] = entry end
    for _, entry in ipairs(owned) do
        local where = entry.name == names.set or entry.name == names.item
        local n, more, err = M.page(tx, entry.name, entry.keys, where and "1 = 1" or "board_id = $1", where and {} or { board_id }, left, entry.order)
        if err or not n then return nil, err end
        left = left - n
        if more then return { success = false, needs_continue = true, deleted = bound - left }, nil end
    end
    if left == 0 then return { success = false, needs_continue = true, deleted = bound }, nil end
    local derr = generated.drop(tx, names)
    if derr then return nil, derr end
    local _, err = tx:execute("DELETE FROM kickside_work_board WHERE board_id = $1", { board_id })
    if err then return nil, err end
    return { success = true, needs_continue = false, deleted = bound - left + (board and 1 or 0) }, nil
end

function M.orphans(db: sql.DB, limit: integer): ({ { prefix: string, board_id: string, claim_version: integer, present: boolean } }?, error?)
    local rows, err = db:query([[SELECT p.*, CASE WHEN EXISTS (SELECT 1 FROM kickside_work_board b WHERE b.board_id=p.board_id) THEN 1 ELSE 0 END AS present
        FROM (SELECT prefix,board_id,claim_version FROM kickside_work_prefix
            WHERE COALESCE((SELECT orphan_after FROM kickside_work_retention WHERE owner_id = 'work'), '') <> '~'
            AND prefix > COALESCE((SELECT orphan_after FROM kickside_work_retention WHERE owner_id = 'work'), '')
            ORDER BY prefix LIMIT $1) p]], { limit })
    if err then return nil, err end
    local out: { { prefix: string, board_id: string, claim_version: integer, present: boolean } } = {}
    for _, row in ipairs(rows or {}) do
        local prefix, perr = codec.need(row, "prefix")
        if perr or not prefix then return nil, perr end
        local board_id, berr = codec.need(row, "board_id")
        if berr or not board_id then return nil, berr end
        local version, verr = codec.need_int(row, "claim_version")
        if verr or not version then return nil, verr end
        out[#out + 1] = { prefix = prefix, board_id = board_id, claim_version = version, present = codec.int(row.present)==1 }
    end
    return out, nil
end

function M.advance_orphans(db: sql.DB, after: string): (boolean?, error?)
    local _, err = db:execute([[INSERT INTO kickside_work_retention (owner_id, orphan_after, board_after, inclusive, board_scan)
        VALUES ('work', $1, '', 0, 'all')
        ON CONFLICT (owner_id) DO UPDATE SET orphan_after = excluded.orphan_after
        WHERE kickside_work_retention.orphan_after <> excluded.orphan_after]], { after })
    if err then return nil, err end
    return true, nil
end

function M.remove_prefix(db: sql.DB, prefix: string, board_id: string): error?
    local drop_err = generated.drop(db, generated.names(board_id))
    if drop_err then return drop_err end
    local _, err = db:execute("DELETE FROM kickside_work_prefix WHERE prefix = $1 AND board_id = $2", { prefix, board_id })
    return err
end
-- Every branch uses the leading board key of an age or partial index. A
-- protected candidate still counts as work for a collection visit; a future
-- timestamp is read independently so a protected old row cannot hide it.
local function age_classes(dialect: string): { { name: string, column: string, window: string, filter: string? } }
    return {
        { name = "kickside_work_item", column = "life_at", window = "trash", filter = "life <> 'live' AND life = 'trashed'" },
        { name = "kickside_work_item", column = "life_at", window = "tombstone", filter = "life <> 'live' AND life = 'purged'" },
        { name = "kickside_work_key_alias", column = "at", window = "tombstone" },
        { name = "kickside_work_change", column = "at", window = "audit" },
        { name = "kickside_work_interval", column = "ended_at", window = "interval", filter = "ended_at IS NOT NULL" },
        { name = "kickside_work_generation", column = "applied_at", window = "audit" },
        { name = "kickside_work_visibility", column = "at", window = "event" },
        { name = "kickside_work_comment", column = "edited_at", window = "event", filter = "deleted = 1" },
        { name = "kickside_work_operation", column = operation_expiry.at(dialect), window = "event", filter = operation_expiry.TERMINAL },
        { name = "kickside_work_approval", column = "at", window = "audit" },
        { name = "kickside_work_stage_run", column = "COALESCE(finished, started)", window = "audit" },
        { name = "kickside_work_job", column = "failed_at", window = "audit", filter = "status = 'failed'" },
    }
end

function M.eligibility_statement(dialect: string): string
    local source = [[jsonb_to_recordset(CAST($1 AS jsonb)) AS v(board_id text, floor bigint, boundary bigint, trash text,
        tombstone text, audit text, interval text, event text)]]
    if dialect ~= "postgres" then
        source = [[(SELECT json_extract(value,'$.board_id') AS board_id, json_extract(value,'$.floor') AS floor, json_extract(value,'$.boundary') AS boundary,
            json_extract(value,'$.trash') AS trash, json_extract(value,'$.tombstone') AS tombstone,
            json_extract(value,'$.audit') AS audit, json_extract(value,'$.interval') AS interval,
            json_extract(value,'$.event') AS event FROM json_each($1)) v]]
    end
    local future: { string } = {}
    local due = {
        "(SELECT 1 FROM kickside_work_item WHERE board_id=v.board_id AND life='purged' AND purge_pending=1" ..
            " ORDER BY life_at,item_id LIMIT 1) IS NOT NULL",
        "(SELECT 1 FROM kickside_work_field_usage WHERE board_id=v.board_id AND items=0 ORDER BY field_id LIMIT 1) IS NOT NULL",
        "(SELECT 1 FROM kickside_work_plugin WHERE board_id=v.board_id AND active=0 AND revision=applied_revision" ..
            " ORDER BY plugin LIMIT 1) IS NOT NULL",
        "(SELECT 1 FROM kickside_work_job WHERE board_id=v.board_id AND status='done' ORDER BY job_id LIMIT 1) IS NOT NULL",
        "(SELECT 1 FROM kickside_work_visibility WHERE board_id=v.board_id AND seq<=v.floor ORDER BY seq DESC LIMIT 1) IS NOT NULL",
        "(SELECT 1 FROM kickside_work_receipt WHERE board_id=v.board_id AND seq<=v.boundary ORDER BY seq DESC LIMIT 1) IS NOT NULL",
    }
    for i, class in ipairs(age_classes(dialect)) do
        local head = " FROM " .. class.name .. " WHERE board_id=v.board_id AND "
            .. (class.filter and (class.filter .. " AND ") or "") .. class.column
        local bound = "v." .. class.window
        due[#due + 1] = "(SELECT 1" .. head .. "<" .. bound ..
            " ORDER BY " .. class.column .. " DESC LIMIT 1) IS NOT NULL"
        future[i] = "(SELECT " .. class.column .. head .. ">=" .. bound ..
            " ORDER BY " .. class.column .. " LIMIT 1) AS future_" .. i
    end
    return "SELECT v.board_id, CASE WHEN " .. table.concat(due, " OR ") .. " THEN 1 ELSE 0 END AS due, " ..
        table.concat(future, ", ") .. " FROM " .. source
end

function M.eligibility(db: local_types.Executor, dialect: string, visits: { domain.RetentionVisit }): ({ [string]: Eligibility }?, error?)
    local params: { domain.Row } = {}
    local by_id: { [string]: domain.RetentionVisit } = {}
    for i, visit in ipairs(visits) do
        local cut = visit.cutoffs
        params[i] = { board_id = visit.board_id, floor = math.max(visit.floor, visit.boundary), boundary = visit.boundary,
            trash = cut.trash, tombstone = cut.tombstone, audit = cut.audit, interval = cut.interval, event = cut.event }
        by_id[visit.board_id] = visit
    end
    local rows, err = db:query(M.eligibility_statement(dialect), { codec.encode(params) })
    if err then return nil, err end
    local classes = age_classes(dialect)
    local result: { [string]: Eligibility } = {}
    for _, row in ipairs(rows or {}) do
        local board_id = row.board_id :: string
        local earliest: integer? = nil
        for i, class in ipairs(classes) do
            local at = codec.text(row["future_" .. i])
            local ms = by_id[board_id].windows[class.window]
            if at and ms then
                local instant, perr = time.parse(time.RFC3339, at)
                if perr or not instant then return nil, perr end
                local due_ms = instant:unix_nano() // 1000000 + ms + 1
                earliest = earliest and math.min(earliest, due_ms) or due_ms
            end
        end
        result[board_id] = { due = codec.int(row.due) == 1, deadline_ms = earliest }
    end
    return result, nil
end

return M
