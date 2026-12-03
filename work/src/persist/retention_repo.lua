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

function M.remove_prefix(db: local_types.Executor, prefix: string, board_id: string): error?
    local drop_err = generated.drop(db, generated.names(board_id))
    if drop_err then return drop_err end
    local _, err = db:execute("DELETE FROM kickside_work_prefix WHERE prefix = $1 AND board_id = $2", { prefix, board_id })
    return err
end
function M.position(db: local_types.Executor): (local_types.Position?, error?)
    local rows, err = db:query([[SELECT board_after, inclusive, board_scan, board_through, discovery_turn, pending_page_budget
        FROM kickside_work_retention WHERE owner_id = 'work']], {})
    if err then return nil, err end
    if not rows or not rows[1] then return nil, errors.new({ kind = errors.INTERNAL, message = "retention position is missing", details = { code = "row_corrupt" } }) end
    local row = rows[1]
    return {
        board_after = row.board_after :: string, inclusive = row.inclusive :: integer,
        board_scan = row.board_scan :: string, board_through = codec.text(row.board_through),
        discovery_turn = row.discovery_turn :: integer, pending_page_budget = row.pending_page_budget :: integer,
    }, nil
end

-- The owner commits each cursor with the board visits it represents. A fold
-- that committed after the visit's read leaves the board immediately due.
function M.advance(tx: sql.Transaction, position: local_types.Position, checkpoints: { local_types.Checkpoint }?, at_end: boolean?,
    orphan_more: boolean?, now: integer): (integer?, error?)
    local ordered = checkpoints or {}
    -- Concurrent advances acquire board row locks in the same order.
    table.sort(ordered, function(a, b) return a.board_id < b.board_id end)
    for _, checkpoint in ipairs(ordered) do
        local _, err = tx:execute([[UPDATE kickside_work_board SET retention_after = $1,
            retention_due_ms = CASE WHEN applied_seq = $2 OR CAST($3 AS bigint) <= $4
                THEN CAST($3 AS bigint) ELSE $4 END
            WHERE board_id = $5]], { checkpoint.after or sql.NULL, checkpoint.applied_seq,
            checkpoint.due_ms or sql.NULL, now, checkpoint.board_id })
        if err then return nil, err end
    end
    local next_due, read_err = M.next_deadline(tx)
    if read_err then return nil, read_err end
    if at_end and (not next_due or next_due > now) then
        position.board_scan, position.pending_page_budget = "all", 0
        if not orphan_more then
            local _, orphan_err = tx:execute("UPDATE kickside_work_retention SET orphan_after = '' WHERE owner_id = 'work' AND orphan_after <> ''", {})
            if orphan_err then return nil, orphan_err end
        end
    end
    local _, err = tx:execute([[UPDATE kickside_work_retention SET board_after = $1, inclusive = $2, board_scan = $3,
        board_through = $4, discovery_turn = $5, pending_page_budget = $6
        WHERE owner_id = 'work' AND (board_after <> $1 OR inclusive <> $2 OR board_scan <> $3
            OR COALESCE(board_through, '') <> COALESCE(CAST($4 AS text), '') OR discovery_turn <> $5 OR pending_page_budget <> $6)]],
        { position.board_after, position.inclusive, position.board_scan, position.board_through or sql.NULL,
            position.discovery_turn, position.pending_page_budget })
    return next_due, err
end

function M.end_key(db: local_types.Executor): (string?, error?)
    local found, err = db:query("SELECT board_id FROM kickside_work_board ORDER BY board_id DESC LIMIT 1", {})
    return found and found[1] and codec.text(found[1].board_id), err
end

local BOARD_FIELDS = "board_id, compiled, applied_seq, tombstone_floor_seq, retention_after, retention_due_ms"

function M.board_page(inclusive: integer): string
    local seek = inclusive == 1 and " >= $1" or " > $1"
    return "SELECT " .. BOARD_FIELDS .. " FROM kickside_work_board WHERE board_id" .. seek ..
        " AND board_id <= $2 ORDER BY board_id LIMIT $3"
end

function M.boards(db: local_types.Executor, position: local_types.Position, limit: integer): ({ domain.Row }?, error?)
    return db:query(M.board_page(position.inclusive),
        { position.board_after, position.board_through, limit })
end

function M.ready_page(): string
    return "SELECT " .. BOARD_FIELDS .. " FROM kickside_work_board WHERE retention_due_ms <= $1 " ..
        "ORDER BY retention_due_ms, board_id LIMIT $2"
end

function M.ready(db: local_types.Executor, now_ms: integer, limit: integer): ({ domain.Row }?, error?)
    return db:query(M.ready_page(), { now_ms, limit })
end

function M.next_deadline(db: local_types.Executor): (integer?, error?)
    local rows, err = db:query([[SELECT retention_due_ms FROM kickside_work_board WHERE retention_due_ms IS NOT NULL
        ORDER BY retention_due_ms, board_id LIMIT 1]], {})
    return rows and rows[1] and codec.int(rows[1].retention_due_ms), err
end

local function past_visit(name: string, dialect: string): string
    local root = dialect == "postgres" and "CAST(i.process_data::jsonb ->> 'visit' AS integer)"
        or "json_extract(i.process_data, '$.visit')"
    local regions = dialect == "postgres" and "jsonb_each(i.process_data::jsonb -> 'region_data') r"
        or "json_each(i.process_data, '$.region_data') r"
    local visit = dialect == "postgres" and "CAST(r.value ->> 'visit' AS integer)" or "json_extract(r.value, '$.visit')"
    return "NOT EXISTS (SELECT 1 FROM kickside_work_item i WHERE i.board_id=$1 AND i.item_id=" .. name .. ".item_id"
        .. " AND i.life<>'purged' AND (COALESCE(" .. root .. ",i.visit)=" .. name .. ".visit"
        .. " OR EXISTS (SELECT 1 FROM " .. regions .. " WHERE " .. visit .. "=" .. name .. ".visit)))"
end

-- The LIMIT barrier is inside the protection expression. Every retained
-- candidate consumes budget and supplies a durable continuation key.
function M.candidate_statement(name: string, projection: string, where: string, order: string, protection: string, seek: string, mark: string, later: string?, equal_order: string?): string
    local head="SELECT " .. projection .. " FROM " .. name .. " WHERE " .. where
    local tail=" ORDER BY " .. order .. " LIMIT " .. mark
    local candidates=head .. seek .. (later and (" ORDER BY " .. (equal_order or order) .. " LIMIT " .. mark) or tail)
    if later then
        -- SQLite cannot seek a row tuple whose first key is an expression.
        -- Two bounded index seeks cover its equal-age and later-age halves.
        candidates="SELECT * FROM (SELECT * FROM (" .. candidates .. ") same_age UNION ALL SELECT * FROM (" .. head .. later .. tail .. ") later_age) candidates" .. tail
    end
    return "SELECT " .. name .. ".*, CASE WHEN " .. protection .. " THEN 1 ELSE 0 END AS eligible FROM (" .. candidates .. ") " .. name
end

local function protected_page(tx: sql.Transaction, board_id: string, entry: local_types.Collection, before: string | integer, limit: integer, anchor: local_types.CollectionPosition?): (local_types.Pruned?, error?)
    local keys: {string}={}
    for key in entry.keys:gmatch("[%w_]+") do keys[#keys+1]=key end
    local params: local_types.SqlParams={board_id,before}
    local order=entry.order or entry.keys
    local columns: {string}={}
    local age=entry.age
    if age then columns[#columns+1]=age end
    for _,key in ipairs(keys) do columns[#columns+1]=key end
    local seek=""
    local later: string?=nil
    if anchor and #anchor.after>0 then
        local marks: {string}={}
        for _,value in ipairs(anchor.after) do params[#params+1]=value;marks[#marks+1]="$" .. #params end
        seek=" AND (" .. table.concat(columns,",") .. ")>(" .. table.concat(marks,",") .. ")"
        if age and age:find("COALESCE",1,true) then
            later=" AND " .. age .. ">" .. marks[1]
            local rest: {string}={}
            for i=2,#marks do rest[#rest+1]=marks[i] end
            seek=" AND " .. age .. "=" .. marks[1] .. " AND (" .. entry.keys .. ")>(" .. table.concat(rest,",") .. ")"
        end
    end
    local inspection_factor=later and 2 or 1
    local bound=limit//(inspection_factor+1)
    if bound==0 then return {removed=0,spent=0,examined=0,more=true,cursor="rows:" .. codec.encode(anchor or {name=entry.name,after={}})},nil end
    params[#params+1]=bound
    local selected="*" .. (age and (", " .. age .. " AS retention_at") or "")
    local statement=M.candidate_statement(entry.name,selected,entry.where,order,entry.protection or "1=1",seek,"$" .. #params,later,entry.keys)
    local rows,err=tx:query(statement,params)
    if err then return nil,err end
    local removed=0
    local after: local_types.SqlParams={}
    for _,row in ipairs(rows or {}) do
        local args: local_types.SqlParams={board_id,before}
        local conditions: {string}={"board_id=$1"}
        after={}
        if age then after[#after+1]=row.retention_at end
        for _,key in ipairs(keys) do
            local value=row[key]
            after[#after+1]=value
            args[#args+1]=value
            conditions[#conditions+1]=key .. "=$" .. #args
        end
        if codec.int(row.eligible) == 1 then
            local action = "DELETE FROM " .. entry.name
            if entry.name == "kickside_work_job" and (row.job_type == "reindex" or row.job_type == "recompute") then
                action = "UPDATE kickside_work_job SET error = NULL, failed_at = NULL"
            end
            local _,derr=tx:execute(action .. " WHERE " .. entry.where .. " AND " .. table.concat(conditions," AND ") .. " AND (" .. (entry.protection or "1=1") .. ")",args)
            if derr then return nil,derr end
            removed=removed+1
        end
    end
    local n=#(rows or {})
    return {removed=removed,spent=n*inspection_factor+removed,examined=n*inspection_factor,more=n==bound,
        cursor=n==bound and ("rows:" .. codec.encode({name=entry.name,after=after})) or nil},nil
end

-- Deleted comments are permanently nonreusable, including comments of purged
-- items. Rows remain the retry addresses until Core commits the exact page.
function M.pending_item(ex: local_types.Executor, board_id: string): (string?, error?)
    local rows, err = ex:query([[SELECT item_id FROM kickside_work_item
        WHERE board_id = $1 AND life = 'purged' AND purge_pending = 1 ORDER BY life_at, item_id LIMIT 1]], { board_id })
    if err or not rows or not rows[1] then return nil, err end
    return codec.need(rows[1], "item_id")
end

function M.collect_item(tx: sql.Transaction, board_id: string, id: string, limit: integer): (local_types.Pruned?, error?)
    local left = limit
    local names = generated.names(board_id)
    local classes = {
        {name = names.set, keys = "item_id, col, value_key", where = "item_id = $1", params = { id }},
        {name = "kickside_work_interval", keys = "item_id, field_id, start_seq", where = "board_id = $1 AND item_id = $2", params = { board_id, id }},
        {name = "kickside_work_stage_run", keys = "item_id, visit, attempt", where = "board_id = $1 AND item_id = $2", params = { board_id, id }},
        {name = "kickside_work_approval", keys = "item_id, visit, actor", where = "board_id = $1 AND item_id = $2", params = { board_id, id }},
        {name = "kickside_work_link", keys = "from_id, type, to_board_id, to_id", where = "board_id = $1 AND from_id = $2", params = { board_id, id }},
        {name = "kickside_work_link", keys = "board_id, from_id, type, to_board_id, to_id", where = "to_board_id = $1 AND to_id = $2", params = { board_id, id }, order = "board_id, from_id, type"},
    }
    for _, class in ipairs(classes) do
        local removed, more, perr = M.page(tx,class.name,class.keys,class.where,class.params,left-1,class.order)
        if perr or not removed then return nil, perr end
        left=left-removed
        if more then return {removed=limit-left,more=true}, nil end
    end
    local _, uerr = tx:execute("UPDATE kickside_work_item SET purge_pending=0 WHERE board_id=$1 AND item_id=$2 AND purge_pending=1", {board_id,id})
    if uerr then return nil,uerr end
    return {removed=limit-left+1,more=true}, nil
end

function M.prune_page(tx: sql.Transaction, dialect: string, board_id: string, limit: integer, cursor: string?,
    cuts: domain.RetentionCutoffs, boundary: integer): (local_types.Pruned?, error?)
    local lock = dialect == "postgres" and " FOR UPDATE" or ""
    local found, read_err = tx:query("SELECT tombstone_floor_seq FROM kickside_work_board WHERE board_id = $1" .. lock, { board_id })
    if read_err then return nil, read_err end
    if not found or not found[1] then return { removed = 0, more = false }, nil end
    local floor, floor_err = codec.need_int(found[1], "tombstone_floor_seq")
    if floor_err or not floor then return nil, floor_err end
    local left = limit
    local examined=0
    local in_visibility=cursor and cursor:sub(1,11)=="visibility:"
    local row_anchor: local_types.CollectionPosition?=nil
    if cursor and cursor:sub(1,5)=="rows:" then
        local decoded,decode_err=codec.stored(cursor:sub(6),{} :: local_types.CollectionPosition)
        if decode_err then return nil,decode_err end
        row_anchor=decoded
    end
    local function page(name: string, keys: string, where: string, params: local_types.SqlParams, order: string?): (boolean, error?)
        local n, more, err = M.page(tx, name, keys, where, params, left, order)
        if err or not n then return false, err end
        left = left - n
        return more == true, nil
    end
    local pages: {local_types.Collection} = {
        { name = "kickside_work_receipt", keys = "command_key", where = "board_id = $1 AND seq <= $2",
            protection = "NOT (" .. operation_expiry.PROTECTED_RECEIPT .. ")", before = boundary > 0 and boundary or nil,
            age = "seq", order = "seq, command_key" },
        { name = "kickside_work_key_alias", keys = "key", where = "board_id = $1 AND at < $2", before = cuts.tombstone, age="at", order = "at, key" },
        { name = "kickside_work_change", keys = "seq, n", where = "board_id = $1 AND at < $2", before = cuts.audit, age="at", order = "at, seq, n" },
        { name = "kickside_work_interval", keys = "item_id, field_id, start_seq", where = "board_id = $1 AND ended_at < $2", before = cuts.interval, age="ended_at", order = "ended_at, item_id, field_id, start_seq" },
        { name = "kickside_work_generation", keys = "generation", where = "board_id = $1 AND applied_at < $2", protection=[[generation < (SELECT generation FROM kickside_work_board WHERE board_id = $1)
            AND NOT EXISTS (SELECT 1 FROM kickside_work_item i WHERE i.board_id = $1 AND i.life IN ('live','trashed') AND i.process_generation <= kickside_work_generation.generation)
            AND NOT EXISTS (SELECT 1 FROM kickside_work_job j WHERE j.board_id = $1 AND j.status BETWEEN 'pending' AND 'running')]], before = cuts.audit, age="applied_at", order = "applied_at, generation" },
        { name = "kickside_work_approval", keys = "item_id, visit, actor", where = "board_id = $1 AND at < $2", protection = past_visit("kickside_work_approval", dialect), before = cuts.audit, age = "at", order = "at, item_id, visit, actor" },
        { name = "kickside_work_stage_run", keys = "item_id, visit, attempt", where = "board_id = $1 AND COALESCE(finished, started) < $2", protection = past_visit("kickside_work_stage_run", dialect), before = cuts.audit, age = "COALESCE(finished, started)", order = "COALESCE(finished, started), item_id, visit, attempt" },
        { name = "kickside_work_job", keys = "job_id", where = "board_id = $1 AND status = 'failed' AND failed_at < $2", before = cuts.audit, age = "failed_at", order = "failed_at, job_id" },
    }
    if not in_visibility then
        local reached = row_anchor == nil
        for _,entry in ipairs(pages) do
            if row_anchor and row_anchor.name==entry.name then reached=true end
            if reached then
                local before = entry.before
                if before then
                    local result,err=protected_page(tx,board_id,entry,before,left,row_anchor)
                    if err or not result then return nil,err end
                    left=left-(result.spent :: integer)
                    examined=examined+(result.examined :: integer)
                    if result.more then return {removed=limit-left-examined,spent=limit-left,examined=examined,more=true,cursor=result.cursor},nil end
                end
                row_anchor=nil
            end
        end
    end
    local associated = {
        { name = "kickside_work_field_usage", keys = "field_id", where = "items = 0" },
        { name = "kickside_work_plugin", keys = "plugin", where = "active = 0 AND revision = applied_revision" },
        { name = "kickside_work_job", keys = "job_id", where = "status = 'done'" },

    }
    for _, entry in ipairs(associated) do
        local more, err = page(entry.name, entry.keys, "board_id = $1 AND (" .. entry.where .. ")", { board_id })
        if err then return nil, err end
        if more then return { removed = limit-left-examined, spent=limit-left, examined=examined, more=true },nil end
    end
    -- Limit candidates before evaluating baseline eligibility. Retained rows
    -- advance a keyset in the existing owner position, just like deleted rows.
    do
        local anchor: local_types.VisibilityPosition = {seq=-1,item=""}
        if cursor and cursor:sub(1,11)=="visibility:" then
            local decoded,decode_err=codec.stored(cursor:sub(12),{} :: local_types.VisibilityPosition)
            if decode_err or not decoded then return nil,decode_err end
            anchor=decoded
        end
        local bound=left//2
        if bound==0 then return {removed=limit-left-examined,spent=limit-left,examined=examined,more=true,cursor="visibility:" .. codec.encode(anchor)},nil end
        local candidates,candidate_err=tx:query([[SELECT item_id,seq FROM kickside_work_visibility
            WHERE board_id=$1 AND seq<=$2 AND (seq,item_id)>($3,$4)
            ORDER BY seq,item_id LIMIT $5]],{board_id,floor,anchor.seq,anchor.item,bound})
        if candidate_err then return nil,candidate_err end
        for _,row in ipairs(candidates or {}) do
            local id,ierr=codec.need(row,"item_id")
            if ierr or not id then return nil,ierr end
            local seq,serr=codec.need_int(row,"seq")
            if serr or not seq then return nil,serr end
            local deleted,delete_err=tx:query([[DELETE FROM kickside_work_visibility
                WHERE board_id=$1 AND item_id=$2 AND seq=$3
                AND (NOT EXISTS (SELECT 1 FROM kickside_work_item i WHERE i.board_id=$1 AND i.item_id=$2)
                    OR seq<(SELECT MAX(v.seq) FROM kickside_work_visibility v
                        WHERE v.board_id=$1 AND v.item_id=$2 AND v.seq<=$4)) RETURNING seq]],
                {board_id,id,seq,floor})
            if delete_err then return nil,delete_err end
            examined=examined+1
            left=left-1-#(deleted or {})
            anchor={seq=seq,item=id}
        end
        if #(candidates or {})==bound then
            return {removed=limit-left-examined,spent=limit-left,examined=examined,more=true,cursor="visibility:" .. codec.encode(anchor)},nil
        end
    end
    local tombs, terr = tx:query([[SELECT item_id, updated_seq FROM kickside_work_item WHERE board_id = $1 AND life = 'purged'
        AND purge_pending = 0 AND life_at < $2 ORDER BY life_at, item_id LIMIT $3]], { board_id, cuts.tombstone, left })
    if terr then return nil, terr end
    local next_floor = floor
    for _, tomb in ipairs(tombs or {}) do
        local id, ierr = codec.need(tomb, "item_id")
        if ierr then return nil, ierr end
        local seq, serr = codec.need_int(tomb, "updated_seq")
        if serr or not seq then return nil, serr end
        local _, derr = tx:execute("DELETE FROM kickside_work_item WHERE board_id = $1 AND item_id = $2", { board_id, id })
        if derr then return nil, derr end
        next_floor = math.max(next_floor, seq)
    end
    if next_floor > floor then
        local _, uerr = board_repo.raise_floor(tx, board_id, next_floor)
        if uerr then return nil, uerr end
    end
    local n = #(tombs or {})
    return { removed = limit - left - examined + n, spent = limit - left + n, examined = examined, more = (left > 0 and n == left) }, nil
end

-- Every branch uses the leading board key of an age or partial index. A
-- protected candidate still counts as work for a collection visit; a future
-- timestamp is read independently so a protected old row cannot hide it.
local function age_classes(dialect: string): { { name: string, column: string, window: string, filter: string? } }
    return {
        { name = "kickside_work_item", column = "life_at", window = "trash", filter = "life = 'trashed'" },
        { name = "kickside_work_item", column = "life_at", window = "tombstone", filter = "life = 'purged'" },
        { name = "kickside_work_key_alias", column = "at", window = "tombstone" },
        { name = "kickside_work_change", column = "at", window = "audit" },
        { name = "kickside_work_interval", column = "ended_at", window = "interval", filter = "ended_at IS NOT NULL" },
        { name = "kickside_work_generation", column = "applied_at", window = "audit" },
        { name = "kickside_work_operation", column = operation_expiry.at(dialect), window = "audit", filter = operation_expiry.TERMINAL },
        { name = "kickside_work_approval", column = "at", window = "audit" },
        { name = "kickside_work_stage_run", column = "COALESCE(finished, started)", window = "audit" },
        { name = "kickside_work_job", column = "failed_at", window = "audit", filter = "status = 'failed'" },
    }
end

function M.eligibility_statement(dialect: string): string
    local source = [[jsonb_to_recordset(CAST($1 AS jsonb)) AS v(board_id text, floor bigint, boundary bigint, trash text,
        tombstone text, audit text, interval text)]]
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
        "(SELECT 1 FROM kickside_work_comment WHERE board_id=v.board_id AND deleted>0 AND deleted<=v.boundary" ..
            " ORDER BY deleted,comment_id LIMIT 1) IS NOT NULL",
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

function M.eligibility(db: local_types.Executor, dialect: string, visits: { domain.RetentionVisit }): ({ [string]: local_types.Eligibility }?, error?)
    local params: { domain.Row } = {}
    local by_id: { [string]: domain.RetentionVisit } = {}
    for i, visit in ipairs(visits) do
        local cut = visit.cutoffs
        params[i] = { board_id = visit.board_id, floor = math.max(visit.floor, visit.boundary), boundary = visit.boundary,
            trash = cut.trash, tombstone = cut.tombstone, audit = cut.audit, interval = cut.interval }
        by_id[visit.board_id] = visit
    end
    local rows, err = db:query(M.eligibility_statement(dialect), { codec.encode(params) })
    if err then return nil, err end
    local classes = age_classes(dialect)
    local result: { [string]: local_types.Eligibility } = {}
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
