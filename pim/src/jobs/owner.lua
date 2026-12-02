-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- One callback budget covers global work, catalog teardown and active retention.
local time = require("time")
local history = require("history")
local database = require("database")
local codec = require("codec")
local catalog_repo = require("catalog_repo")
local receipt_repo = require("receipt_repo")
local release_repo = require("release_repo")
local release_job_repo = require("release_job_repo")
local maintenance_repo = require("maintenance_repo")
local product_repo = require("product_repo")
local threads = require("threads")
local policy = require("policy")
local types = require("types")
local persist_types = require("persist_types")

local cleanup = require("cleanup")
local assets = require("assets")
local component = require("component")
local creation_repo = require("creation_repo")
local maintenance = require("maintenance")

local json = require("json")
local references = require("references")
local failure = require("failure")
local jobs_types = require("jobs_types")
local M = {}

-- A half share for trash still leaves a full four-unit tombstone retirement.
local MIN_RETENTION_ROWS = 8
local RELEASE_RECHECK_MS = 60 * 1000

local function reclaim_creations(db: persist_types.Database, limit: integer, before: string):
    (jobs_types.Reclaimed?, error?)
    local candidates, err = creation_repo.stale(db, before, limit)
    if err or not candidates then return nil, err end
    if #candidates == 0 then return { removed = 0, examined = 0, more = false }, nil end

    local ids: { string } = {}
    for _, row in ipairs(candidates) do ids[#ids + 1] = row.component_id end
    local components, lookup_err = component.list_system({ component_ids = ids, limit = #ids })
    if lookup_err then return nil, lookup_err end
    local present: { [string]: boolean } = {}
    for _, row in ipairs(components or {}) do present[row.component_id] = true end

    return database.with_tx("expire creation reservations", function(tx): (jobs_types.Reclaimed?, error?)
        local removed = 0
        for _, row in ipairs(candidates) do
            local expired, expire_err = creation_repo.expire(tx, row, present[row.component_id] == true, before)
            if expire_err then return nil, expire_err end
            if expired then removed = removed + 1 end
        end
        return { removed = removed, examined = #candidates, more = #candidates == limit }, nil
    end, db)
end

-- Each row class receives a share, including classes whose oldest rows are
-- protected. The catalog lock is shared with projection folding.
local function prune(db: persist_types.Database, catalog_id: string, cutoffs: { [string]: string },
    limit: integer, cursor: jobs_types.Cursor, had_cursor: boolean): (jobs_types.Pruned?, error?)
    return database.with_tx("retention", function(tx: persist_types.Transaction, dialect: string): (jobs_types.Pruned?, error?)
        local catalog, cerr = catalog_repo.get(tx, catalog_id, dialect)
        if cerr then return nil, cerr end
        if not catalog then return { removed = 0, spent = 0, more = false }, nil end
        local out: jobs_types.Pruned = { removed = 0, spent = 0, more = false }
        local defaults: { [string]: boolean } = {}
        for _, attr in pairs(catalog.compiled.attributes) do
            if attr.default ~= nil then
                for _, ref in ipairs(references.collect(attr, attr.default)) do
                    if ref.value.ref[1] == "term" then defaults[ref.value.ref[2]] = true end
                end
            end
        end
        local classes: { string } = { "release_unsettled", "release_job", "release_abandoned", "proposal", "import_map", "import_work",
            "publication", "release", "generation", "term", "usage", "history", "tombstone" }
        local start = cursor.next or 1
        for offset = 0, #classes - 1 do
            local n = (start + offset - 1) % #classes + 1
            local name = classes[n] :: string
            local quota = limit - out.spent
            if out.spent == limit then
                out.more = true
                break
            end
            local removed, spent, more = 0, 0, false
            local err: error? = nil
            if name == "release_unsettled" then
                if not (cursor.complete or {})[name] then
                    local rows, settle_err = release_job_repo.settle_page(tx, catalog_id, cursor.release_after or "", quota)
                    if settle_err or not rows then return nil, settle_err end
                    spent, more = #rows, #rows == quota
                    cursor.release_after = more and (rows[#rows].request_id :: string) or nil
                    if not more then (cursor.complete :: { [string]: boolean })[name] = true end
                end
            elseif name == "release" or name == "generation" or name == "term" then
                if cutoffs.audit and not (cursor.complete or {})[name] then
                    local page, page_err = maintenance_repo.archive_page(tx, catalog, name, cutoffs.audit,
                        quota, cursor.archives[name], defaults)
                    if page_err or not page then return nil, page_err end
                    removed, spent = page.removed, page.spent
                    cursor.archives[name] = page.cursor
                    if not page.cursor and removed == 0 then (cursor.complete :: { [string]: boolean })[name] = true end
                    more = page.cursor ~= nil or removed > 0
                end
            elseif name == "history" then
                if cutoffs.audit then
                    removed, err = history.prune(tx, catalog_id, cutoffs.audit, quota)
                    spent, more = removed, removed == quota
                end
            elseif name == "publication" then
                if cutoffs.audit then
                    removed, err = release_repo.prune_publications(tx, catalog_id, cutoffs.audit, quota)
                    spent = removed
                    more = removed == quota
                end
            elseif name == "tombstone" then
                -- Three exact subject seeks plus one owner deletion per product.
                local capacity = math.min(33, quota // 4)
                if capacity > 0 then
                    out.tombstones, err = maintenance_repo.tombstones(tx, catalog_id, cutoffs.tombstone :: string, capacity)
                    spent = 4 * #(out.tombstones or {})
                    more = #(out.tombstones or {}) == capacity
                else more = true end
                if more then cursor.next = n end
            else
                local page, page_err = maintenance_repo.prune_class(tx, catalog_id, name, cutoffs[name], quota)
                if page_err or not page then return nil, page_err end
                removed, spent, more = page.removed, page.removed, page.more
            end
            if err or not removed or not spent then return nil, err end
            -- Deletion can remove a generation or term's last protection.
            if removed > 0 then cursor.complete = {} end
            out.removed = out.removed + removed
            out.spent = out.spent + spent
            out.more = out.more or more
            if spent > 0 and out.spent == limit then cursor.next = n % #classes + 1 end
        end
        -- Cycle/completion metadata alone does not make an idle checkpoint dirty.
        if out.spent == 0 and not had_cursor and cursor.trash == nil and not out.more then return out, nil end
        local encoded = json.encode(cursor)
        local _, uerr = catalog_repo.set_retention_cursor(tx, catalog_id, encoded)
        if uerr then return nil, uerr end
        return out, nil
    end, db)
end

local function retain(db: persist_types.Database, base:types.Policy, catalog_id: string, r: persist_types.Row, limit: integer, cycle: string, now: integer, now_at: string): (jobs_types.Retained?, error?)
    local decoded, derr = codec.decode_row(r, { compiled = "json" })
    if derr or not decoded then return nil, derr end
    local compiled = decoded.compiled :: types.Compiled
    local effective = policy.effective(base, compiled.policy)
    local cutoffs: { [string]: string } = {}
    for class, seconds in pairs(policy.cutoffs(effective, now)) do
        cutoffs[class] = time.unix(seconds, 0):utc():format(time.RFC3339)
    end
    local parsed, jerr = json.decode((r.retention_after or "{}") :: string)
    if jerr or type(parsed) ~= "table" then return nil, failure.corrupt("retention cursor is malformed", "retention_after") end
    local cursor = parsed :: jobs_types.Cursor
    cursor.archives = cursor.archives or {}
    local had_cursor = cursor.trash ~= nil or cursor.release_after ~= nil or next(cursor.archives) ~= nil
    if cursor.cycle ~= cycle then
        cursor.cycle = cycle
        cursor.complete = {}
    end
    cursor.complete = cursor.complete or {}
    local deadline, qerr = maintenance_repo.deadline(db, catalog_id, effective, cutoffs)
    if qerr then return nil, qerr end
    local media, media_err = assets.retain(db, catalog_id, math.min(10, (limit - MIN_RETENTION_ROWS) // 2), now_at)
    if media_err or not media then return nil, media_err end
    if media.deadline_ms then deadline = deadline and math.min(deadline, media.deadline_ms) or media.deadline_ms end
    limit = limit - media.spent
    local share = math.max(1, limit // 2)
    local rows, scan_err = product_repo.trashed(db, catalog_id, cutoffs.trash :: string, share, cursor.trash)
    if scan_err or not rows then return nil, scan_err end
    local purged, purge_err = maintenance.purge(catalog_id, rows, now_at)
    if purge_err or not purged then return nil, purge_err end
    local spent = #rows
    local last = rows[spent]
    cursor.trash = spent == share and json.encode({ at = last.state_at, id = last.product_id }) or nil
    local pruned, prerr = prune(db, catalog_id, cutoffs, limit - spent, cursor, had_cursor)
    if prerr or not pruned then return nil, prerr end
    local unsettled, release_err = release_job_repo.has_unsettled(db, catalog_id)
    if release_err then return nil, release_err end
    if unsettled then
        local recheck = now * 1000 + RELEASE_RECHECK_MS
        deadline = deadline and math.min(deadline, recheck) or recheck
    end
    local tombs = pruned.tombstones or {}
    if #tombs > 0 then
        -- The final purge is projected. Product IDs cannot be restored/reused;
        -- older release/model writers lose the thread-head guard and rebuild
        -- against that permanent fence. Never retire reusable term identities.
        local subjects: { string } = {}
        for _, row in ipairs(tombs) do
            for _, prefix in ipairs({ "p:", "r:", "model-release:" }) do subjects[#subjects + 1] = prefix .. row.product_id end
        end
        local client, open_err = threads.open()
        if open_err or not client then return nil, open_err end
        local retired, rerr = threads.retire_subjects(client, catalog_id, subjects)
        if rerr then return nil, rerr end
        if not retired then return nil, failure.corrupt("subject retirement returned no result") end
        local removed, derr = database.with_tx("retired tombstones", function(tx: persist_types.Executor, dialect: string): (integer?, error?)
            local catalog, cerr = catalog_repo.get(tx, catalog_id, dialect)
            if cerr then return nil, cerr end
            if not catalog then return 0, nil end
            return maintenance_repo.prune_tombstones(tx, catalog_id, tombs, catalog.tombstone_floor_seq)
        end, db)
        if derr or not removed then return nil, derr end
        pruned.removed = pruned.removed + removed
    end
    return { removed = purged + pruned.removed + media.deleted, spent = spent + pruned.spent + media.spent,
        more = spent == share or pruned.more or media.more, skipped = purged < spent, deadline_ms = deadline, asset_error = media.error }, nil
end

function M.sweep(db: persist_types.Database, base: types.Policy, now: time.Time, cursor: persist_types.Position?):
    (persist_types.Position?, boolean, integer?, jobs_types.OwnerResult)
    local position: persist_types.Position = cursor or { catalog_id = "", inclusive = 0, product_after = "" }
    local batch, catalogs = base.maintenance_rows, base.maintenance_catalogs
    local global_share = math.min(50, batch // 4)
    local seconds = now:unix()
    local instant = now:unix_nano()
    local now_at = now:utc():format(time.RFC3339)
    local cutoff = policy.cutoffs(base, seconds).pending_creation
    local creation_before = time.unix(cutoff, 0):utc():format(time.RFC3339)
    local reclaimed, reclaim_err = reclaim_creations(db, global_share, creation_before)
    if reclaim_err or not reclaimed then return nil, false, nil, { success = false, error = reclaim_err } end
    local expired, expire_err = database.with_tx("global receipt expiry", function(tx)
        return receipt_repo.expire_orphans(tx, global_share, now_at)
    end, db)
    if expire_err or not expired then return nil, false, nil, { success = false, error = expire_err } end
    local expire_more = expired == global_share
    local global_deadline, deadline_err = maintenance_repo.global_deadline(db, base.pending_creation_days, creation_before, now_at)
    if deadline_err then return nil, false, nil, { success = false, error = deadline_err } end
    local page, scan_err = maintenance_repo.catalogs(db, db:type(), position, catalogs + 1)
    if scan_err or not page then return nil, false, nil, { success = false, error = scan_err } end
    local spent = reclaimed.examined + expired
    local cleanup_limit = batch - spent
    local cleanup_catalogs = catalogs
    if #page > 0 then
        if catalogs == 1 then
            cleanup_catalogs = position.cleanup_turn or 0
        else
            cleanup_catalogs = math.max(catalogs // 2, catalogs - #page)
            cleanup_limit = math.min(batch // 2, cleanup_limit - MIN_RETENTION_ROWS)
        end
    end
    local cleaned, cerr = cleanup.run(db, cleanup_limit, cleanup_catalogs, now_at)
    if cerr or not cleaned then return nil, false, nil, { success = false, error = cerr } end
    local blocked = cleaned.blocked
    local deleted = reclaimed.removed + expired + cleaned.deleted
    spent = spent + cleaned.spent
    local visited = cleaned.catalogs
    local scan_limit = catalogs - visited
    -- Keep one archive scan cycle across installation pages and repeat sweeps.
    -- The singleton's former product cursor is unused by per-catalog trash scans.
    local cycle = position.product_after ~= "" and position.product_after or tostring(instant)
    local last_catalog_id: string? = nil
    local deadline = position.deadline_ms
    if global_deadline then deadline = deadline and math.min(deadline, global_deadline) or global_deadline end
    if cleaned.deadline_ms then deadline = deadline and math.min(deadline, cleaned.deadline_ms) or cleaned.deadline_ms end
    local scan_more = #page > scan_limit
    local backlog, deferred = position.pending == 1 or reclaimed.more or expire_more, false
    for i = 1, math.min(#page, scan_limit) do
        if batch - spent < MIN_RETENTION_ROWS then
            scan_more = true
            break
        end
        local row = page[i]
        local catalog_id, iderr = codec.need(row, "catalog_id")
        if iderr or not catalog_id then return nil, false, nil, { success = false, error = iderr } end
        local teardown, qerr = codec.need_int(row, "teardown")
        if qerr then return nil, false, nil, { success = false, error = qerr } end
        last_catalog_id = catalog_id
        if teardown == 0 then
            local limit = math.min(50, batch - spent)
            local retained, rerr = retain(db, base, catalog_id, row, limit, cycle, seconds, now_at)
            visited = visited + 1
            if rerr then
                blocked[#blocked + 1] = { component_id = catalog_id, error = rerr }
                spent = spent + limit
            elseif retained then
                local asset_error = retained.asset_error
                if asset_error then blocked[#blocked + 1] = { component_id = catalog_id, error = asset_error } end
                deleted = deleted + retained.removed
                spent = spent + retained.spent
                backlog = backlog or retained.more
                deferred = deferred or retained.skipped == true
                if retained.deadline_ms then deadline = deadline and math.min(deadline, retained.deadline_ms) or retained.deadline_ms end
            end
        end
    end
    local next_position, more, next_deadline = policy.sweep_position(position, {
        last_catalog_id = last_catalog_id, scan_more = scan_more, backlog = backlog,
        deferred = deferred or cleaned.needs_continue, cycle = cycle, deadline_ms = deadline, now_ms = instant // 1000000,
        cleanup_turn = catalogs == 1 and last_catalog_id ~= nil and cleaned.needs_continue and 1 or 0,
    })
    return next_position, more, next_deadline, { success = true, blocked = blocked, deleted = deleted, catalogs = visited }
end
return M
