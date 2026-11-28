-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local clock = require("clock")
local rows = require("rows")
local board_repo = require("board_repo")
local item_repo = require("item_repo")
local cleanup = require("cleanup")
local maintenance = require("maintenance")
local policy = require("policy")
local retention_rules = require("retention_rules")
local defaults = require("defaults")
local component = require("component")
local database = require("database")
local codec = require("codec")
local read_threads = require("read_threads")
local domain = require("domain")
local types = require("types")
local storage = require("storage")
local security = require("security")

local limits = require("limits")
local M = {}

-- A native slot page can remove 100 runs, its slot and the Work owner row.
local SLOT_BUDGET = 105

local function retain(client: domain.ThreadClient, board_id: string, limit: integer, after: string,
    expired: { domain.Row }, state: domain.RetentionVisit): (types.BoardPage?, error?)
    local purged, err = maintenance.purge_items(client, board_id, expired)
    if err or not purged then return nil, err end
    local spent = #expired
    if limit - spent < SLOT_BUDGET then return { removed = purged, spent = spent, after = after }, nil end
    if after == "" or after:sub(1, 11) == "operations:" then
        local operation_after = after:sub(12)
        local retired, rerr, next_after = cleanup.retire_operation(board_id, state.cutoffs.audit, nil, nil, operation_after)
        if rerr then return nil, rerr end
        if next_after then
            return { removed = purged + (retired and 1 or 0), spent = spent + (retired and SLOT_BUDGET or 2),
                after = "operations:" .. next_after }, nil
        end
        after = ""
    end
    local pruned, perr = cleanup.prune(board_id, limit - spent, after, state.cutoffs, state.boundary)
    if perr or not pruned then return nil, perr end
    spent = spent + (pruned.spent or pruned.removed)
    local continuation: string? = nil
    if pruned.more then continuation = pruned.cursor or ""
    elseif spent > (pruned.examined or 0) then continuation = "" end
    return { removed = purged + pruned.removed, spent = spent, after = continuation }, nil
end

local function visit(client: domain.ThreadClient, state: domain.RetentionVisit, limit: integer,
    eligibility: storage.Eligibility): (types.BoardPage?, error?)
    local board_id = state.board_id
    if not eligibility.due and not state.after and state.boundary <= state.floor then
        return { removed = 0, spent = 0, deadline_ms = eligibility.deadline_ms }, nil
    end
    local db, err = database.open()
    if not db then return nil, err end
    if state.boundary > state.floor then
        local _, floor_err = board_repo.raise_floor(db, board_id, state.boundary)
        if floor_err then db:release(); return nil, floor_err end
    end
    local expired, trash_err = item_repo.expired_trash(db, board_id, state.cutoffs.trash, limit)
    db:release()
    if trash_err then return nil, trash_err end
    local page, retain_err = retain(client, board_id, limit, state.after or "", expired or {}, state)
    if retain_err or not page then return nil, retain_err end
    page.deadline_ms = eligibility.deadline_ms
    return page, nil
end

function M.run(_input: unknown): types.Result
    local settings, settings_err = limits.read()
    if settings_err or not settings then return { success = false, error = settings_err } end
    if not security.can("threads.prune_boundary.read", "work.board") then
        return { success = false, error = errors.new({ kind = errors.PERMISSION_DENIED, message = "Work board prune boundary read denied" }) }
    end
    local db, err = database.open()
    if not db then return { success = false, error = err } end
    -- Reserve a board visit even when prefix discovery has a full page.
    local orphan_limit = settings.retention_batch - SLOT_BUDGET
    local orphans, qerr = rows.orphans(db, orphan_limit)
    db:release()
    if qerr then return { success = false, error = qerr } end
    local client, cerr = read_threads.open()
    if cerr or not client then return { success = false, error = cerr } end
    local found, deleted = orphans or {}, 0
    local blocked: { types.Blocked } = {}
    for _, row in ipairs(found) do
        local done, rerr = false, nil
        if not row.present then done, rerr = maintenance.release_prefix(client, row.prefix, row.claim_version, row.board_id, clock.now()) end
        if rerr then blocked[#blocked + 1] = { component_id = row.board_id, prefix = row.prefix, error = rerr }
        elseif done then deleted = deleted + 1 end
    end
    local orphan_more = #found == orphan_limit
    db, err = database.open()
    if not db then return { success = false, error = err } end
    local _, advance_err = rows.advance_orphans(db, orphan_more and found[#found].prefix or "~")
    if advance_err then db:release(); return { success = false, error = advance_err } end
    local left = settings.retention_batch - #found
    local base, serr = defaults.read()
    if serr or not base then db:release(); return { success = false, error = serr } end
    local position, poserr = rows.position(db)
    if poserr or not position then db:release(); return { success = false, error = poserr } end
    if position.board_scan == "pending" and position.pending_page_budget == 0 then position.board_scan = "all" end
    local scanning = position.board_scan == "all"
    if scanning and not position.board_through then
        local bound, bound_err = rows.end_key(db)
        if bound_err then db:release(); return { success = false, error = bound_err } end
        position.board_through = bound
    end
    local now = clock.deadline(0)
    local board_limit = math.min(left, settings.cleanup_batch)
    local ready_limit = scanning and math.max(1, board_limit // 2) or board_limit
    local ready, ready_err = rows.ready(db, now.ns // 1000000, ready_limit)
    if ready_err or not ready then db:release(); return { success = false, error = ready_err } end
    local directory: { domain.Row } = {}
    if scanning and position.board_through then
        local available, read_err = rows.boards(db, position, board_limit + 1)
        if read_err or not available then db:release(); return { success = false, error = read_err } end
        directory = available
    end
    db:release()

    local ids: { string } = {}
    local selected: { [string]: domain.Row } = {}
    local function add(page: { domain.Row }, limit: integer)
        for i = 1, math.min(#page, limit) do
            local row = page[i]
            local id = row.board_id :: string
            if not selected[id] and #ids < board_limit then
                ids[#ids + 1] = id
                selected[id] = row
            end
        end
    end
    -- A ready board goes first. If that consumed the board/mutation
    -- allowance without moving discovery, its next callback leads with discovery.
    local discovery_first = position.discovery_turn == 1
    if discovery_first then add(directory, math.max(1, board_limit - ready_limit)) end
    add(ready, ready_limit)
    add(directory, board_limit)

    local deleting: { [string]: boolean } = {}
    if #ids > 0 then
        local components, list_err = component.list_system({ component_ids = ids, include = { meta = false }, limit = #ids })
        if list_err then return { success = false, error = list_err } end
        for _, entry in ipairs(components or {}) do deleting[entry.component_id] = entry.deleting_at ~= nil end
    end
    local visits: { domain.RetentionVisit } = {}
    local states: { [string]: domain.RetentionVisit } = {}
    local cached: { [integer]: string } = {}
    for _, id in ipairs(ids) do
        if not deleting[id] then
            local boundary, boundary_err = client:prune_boundary({ thread_id = id })
            if not boundary then return { success = false, error = boundary_err } end
            local row = selected[id] :: domain.Row
            local compiled, config_err = codec.compiled(row.compiled)
            if config_err or not compiled then return { success = false, error = config_err } end
            local effective, policy_err = policy.effective(base :: domain.JsonObject, compiled.policy_overrides)
            if policy_err or not effective then return { success = false, error = policy_err } end
            local state, state_err = retention_rules.prepare(id, row.tombstone_floor_seq :: integer,
                boundary.max_pruned_seq, codec.text(row.retention_after), effective, now, cached)
            if state_err or not state then return { success = false, error = state_err } end
            visits[#visits + 1], states[id] = state, state
        end
    end
    local eligibility: { [string]: storage.Eligibility } = {}
    if #visits > 0 then
        db, err = database.open()
        if not db then return { success = false, error = err } end
        local found, read_err = rows.eligibility(db, db:type(), visits)
        db:release()
        if read_err or not found then return { success = false, error = read_err } end
        eligibility = found
    end

    local checkpoints: { storage.Checkpoint } = {}
    local served: { [string]: boolean } = {}
    local visit_err: error? = nil
    for _, id in ipairs(ids) do
        if left < SLOT_BUDGET then break end
        local state = states[id]
        local row = selected[id]
        local page: types.BoardPage = { removed = 0, spent = 0 }
        if state then
            local collected, rerr = visit(client, state, left, eligibility[id] :: storage.Eligibility)
            if rerr or not collected then visit_err = rerr; break end
            page = collected
        end
        local due = page.deadline_ms
        if page.after then
            local again = clock.deadline(0).ns // 1000000
            due = due and math.min(due, again) or again
        end
        if codec.text(row.retention_after) ~= page.after or codec.int(row.retention_due_ms) ~= due then
            checkpoints[#checkpoints + 1] = { board_id = id, applied_seq = row.applied_seq :: integer, after = page.after, due_ms = due }
        end
        deleted, left = deleted + page.removed, left - page.spent
        served[id] = true
    end

    local advanced = 0
    for _, row in ipairs(directory) do
        local id = row.board_id :: string
        if not served[id] then break end
        position.board_after, position.inclusive = id, 0
        advanced = advanced + 1
    end
    local discovery_more = scanning and advanced < #directory
    if scanning then
        if advanced > 0 then position.pending_page_budget = position.pending_page_budget + 1 end
        position.discovery_turn = not discovery_first and discovery_more
            and ((advanced == 0 and #ready > 0) or left < SLOT_BUDGET) and 1 or 0
        if not discovery_more then
            position.board_after, position.inclusive, position.board_through = "", 0, nil
            position.board_scan = "pending"
        end
    else
        position.pending_page_budget = math.max(0, position.pending_page_budget - 1)
    end
    local deadline, save_err = database.with_tx(function(tx)
        return rows.advance(tx, position, checkpoints, not discovery_more, orphan_more, clock.deadline(0).ns // 1000000)
    end)
    if save_err then return { success = false, error = save_err } end
    local due_now = deadline ~= nil and deadline <= clock.deadline(0).ns // 1000000
    return { success = visit_err == nil, error = visit_err, deleted = deleted, blocked = blocked,
        needs_continue = orphan_more or discovery_more or due_now, deadline_ms = deadline }
end
return M
