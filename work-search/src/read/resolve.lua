-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_client = require("board_client")
local db = require("db")
local index_repo = require("index_repo")
local time = require("time")
local types = require("types")
local work = require("work")

local PLUGIN = "kickside.work.search:plugin"
local PROJECTION = "kickside.work.search:items"
local VERIFICATION_BATCH = 200
local VERIFICATION_LIMIT = 2500

local function resolve_ids(request: work.SearchRequest, scope: string): (work.SearchMatch?, error?)
    local as_of, generation = request.stamp.as_of, request.stamp.generation
    if not as_of or not generation then
        return nil, errors.new({ kind = errors.INVALID, message = "Search requires a Work read stamp",
            details = { code = "search_stamp_required" } })
    end
    local board, open_err = board_client.open()
    if open_err or not board then return nil, open_err end
    local raw, err = assert(board.plugin_context)(board, { board_id = request.board_id, plugin = PLUGIN })
    if err or not raw then return nil, err end
    local context = raw :: work.PluginContext
    local attachment = context.attachment_id
    local projection = context.projections[PROJECTION]
    if not attachment or context.lifecycle.state == "failed" or context.lifecycle.state == "stale" or (projection and projection.parked) then
        return nil, errors.new({ kind = errors.UNAVAILABLE, message = "Work Search projection is unavailable",
            details = { code = "search_unavailable" } })
    end

    local deadline = time.now():utc():add(1500 * time.MILLISECOND):format(time.RFC3339NANO)
    local rows, index_err = db.with_snapshot(function(tx: db.Transaction, sqlite: boolean): ({ types.Candidate }?, error?)
        return index_repo.candidates(tx, sqlite, attachment, generation, scope, request.query, VERIFICATION_LIMIT + 1)
    end)
    if index_err or not rows then return nil, index_err end
    local query = assert(board.query)
    local ids: { string } = {}
    for first = 1, math.min(#rows, VERIFICATION_LIMIT), VERIFICATION_BATCH do
        local last = math.min(#rows, VERIFICATION_LIMIT, first + VERIFICATION_BATCH - 1)
        local candidates: { string } = {}
        for i = first, last do candidates[#candidates + 1] = rows[i].item_id end
        local raw_page, read_err = query(board, { board_id = request.board_id, min_seq = as_of,
            where = { field = "id", op = "in", value = candidates }, limit = #candidates, budget = { deadline = deadline } })
        if read_err and read_err:kind() == errors.TIMEOUT then return { ids = ids, incomplete = true }, nil end
        if read_err or not raw_page then return nil, read_err end
        local page = raw_page :: work.QueryResult
        if page.as_of ~= as_of or page.generation ~= generation then
            return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "Work changed while verifying search candidates",
                details = { code = "search_snapshot_changed" } })
        end
        if page.reindexing or (page.after and not page.incomplete) then
            return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "Work Search could not verify its candidate page",
                details = { code = "search_verification_pending" } })
        end
        local current: { [string]: integer } = {}
        for _, item in ipairs(page.items) do current[item.id] = item.updated_seq end
        for i = first, last do
            local row = rows[i]
            if current[row.item_id] == row.source_seq then ids[#ids + 1] = row.item_id end
            if #ids == request.limit then
                return { ids = ids, incomplete = (page.incomplete or i < #rows) or nil }, nil
            end
        end
        if page.incomplete then return { ids = ids, incomplete = true }, nil end
    end
    return { ids = ids, incomplete = (#rows > VERIFICATION_LIMIT) or nil }, nil
end

return { resolve_ids = resolve_ids }
