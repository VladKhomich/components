-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local codec = require("codec")
local comments = require("comments")
local database = require("database")
local domain = require("domain")
local jobs = require("jobs")
local operation_repo = require("operation_repo")
local retention = require("retention")
local storage = require("storage")
local threads = require("threads")
local M = {}

local function retire_comments(board_id: string, limit: integer, item_id: string?, boundary: integer?): (storage.Pruned?, error?)
    local bound = math.min(100, limit // 2)
    if bound == 0 then return { removed = 0, more = true }, nil end
    local page, err = database.with_db(function(db)
        return comments.retirable_page(db, board_id, item_id, boundary, bound)
    end)
    if err or not page then return nil, err end
    if #page == 0 then return { removed = 0, more = false }, nil end
    local ids: { string } = {}
    local subjects: { string } = {}
    for _, row in ipairs(page) do
        local id, ierr = codec.need(row, "comment_id")
        if ierr or not id then return nil, ierr end
        ids[#ids + 1], subjects[#subjects + 1] = id, "c:" .. id
    end
    local retirement_err = threads.retire(board_id, subjects)
    if retirement_err then return nil, retirement_err end
    return database.with_tx(function(tx): (storage.Pruned?, error?)
        local deleted, delete_err = comments.delete_ids(tx, board_id, ids)
        if delete_err or not deleted then return nil, delete_err end
        return { removed = #ids + deleted, more = #ids == bound }, nil
    end)
end

local function collect(board_id: string, limit: integer): (storage.Pruned?, error?)
    local id, err = database.with_db(function(db) return retention.pending_item(db, board_id) end)
    if err then return nil, err end
    if not id then return { removed = 0, more = false }, nil end
    -- Jobs removes at most 100 run rows and one slot.
    if limit < 103 then return { removed = 0, more = true }, nil end
    local n, job_err = jobs.purge_slot({ namespace = "kickside.work", scope = board_id, key = "advance:" .. id })
    if job_err then
        local details = job_err:details() or {}
        if details.cleanup_pending then return { removed = codec.int(details.deleted_runs) or 0, more = true }, nil end
        return nil, job_err
    end
    local reserved = n == 1 and 101 or 0
    local page, comment_err = retire_comments(board_id, limit - reserved, id)
    if comment_err or not page then return nil, comment_err end
    reserved = reserved + page.removed
    if page.more or limit - reserved < 2 then return { removed = reserved, more = true }, nil end
    local retirement_err = threads.retire(board_id, { "i:" .. id })
    if retirement_err then return nil, retirement_err end
    reserved = reserved + 1
    local collected, collection_err = database.with_tx(function(tx)
        return retention.collect_item(tx, board_id, id, limit - reserved)
    end)
    if collection_err or not collected then return nil, collection_err end
    collected.removed = collected.removed + reserved
    return collected, nil
end

function M.prune(board_id: string, limit: integer, cursor: string?, cuts: domain.RetentionCutoffs, boundary: integer): (storage.Pruned?, error?)
    local collected, err = collect(board_id, limit)
    if err or not collected then return nil, err end
    if collected.more then collected.cursor = cursor; return collected, nil end
    local removed, more = 0, false
    if boundary > 0 then
        local page, comment_err = retire_comments(board_id, limit, nil, boundary)
        if comment_err or not page then return nil, comment_err end
        removed, more = page.removed, page.more
    end
    if removed == limit then return { removed = removed, more = true, cursor = cursor }, nil end
    local pruned, prune_err = database.with_tx(function(tx, dialect)
        return retention.prune_page(tx, dialect, board_id, limit - removed, cursor, cuts, boundary)
    end)
    if prune_err or not pruned then return nil, prune_err end
    local spent = pruned.spent or pruned.removed
    pruned.spent = (spent :: integer) + removed
    pruned.removed = pruned.removed + removed
    pruned.more = pruned.more or more
    return pruned, nil
end

function M.retire_operation(board_id: string, before: string, kind: string?, key: string?, after: string?): (boolean?, error?, string?)
    local row, rerr = database.with_db(function(db, dialect)
        return operation_repo.retirement_candidate(db, dialect, board_id, before, kind, key, after)
    end)
    if rerr then return nil, rerr end
    if not row then return false, nil end
    local next_after = not kind and (codec.encode({ at = row.retention_at, id = row.operation_id }) :: string) or nil
    if codec.int(row.eligible) ~= 1 then return false, nil, next_after end
    local id = row.operation_id :: string
    local subject = (row.kind :: string) .. ":" .. id
    local _, perr = jobs.purge_slot({ namespace = "kickside.work", scope = board_id, key = subject })
    if perr then
        if not kind and (perr:details() or {}).cleanup_pending then return true, nil, after or "" end
        return nil, perr
    end
    local retirement_err = threads.retire(board_id, { subject })
    if retirement_err then return nil, retirement_err end
    local deleted, derr = database.with_db(function(ex, dialect) return operation_repo.delete_retirable(ex, dialect, board_id, id, before) end)
    return deleted, derr, next_after
end

return M
