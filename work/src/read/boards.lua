-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- The boards a caller can read, and the rule that picks one: an explicit id,
-- otherwise the caller's only readable board.
local board_display = require("board_display")
local component = require("component")
local access = require("access")
local consts = require("consts")
local domain = require("domain")
local component_types = require("component_types")

local database = require("database")
local codec = require("codec")
local query_sql = require("query_sql")
local principals = require("principals")
local reads = require("reads")
local board_meta = require("board_meta")
local storage = require("storage")
local board_repo = require("board_repo")
local item_index = require("item_index")
local trim = require("text").trim
local M = {}

-- Summarize the caller's bounded board page.
function M.summarize(out: { domain.BoardSummary }, include_counts: boolean): error?
    if #out == 0 then return nil end
    local ids: { unknown } = {}
    local summaries: { [string]: domain.BoardSummary } = {}
    for i, board in ipairs(out) do
        ids[i] = board.board_id
        summaries[board.board_id] = board
    end
    local selected, read_err = database.with_db(function(db: storage.Database, dialect: string): ({ boards: { domain.Board }, dialect: string }?, error?)
        local boards, err = board_repo.many(db, ids)
        if not boards then return nil, err end
        return { boards = boards, dialect = dialect }, nil
    end)
    if not selected then return read_err end
    local boards, dialect = selected.boards, selected.dialect
    for _, board in ipairs(boards) do summaries[board.board_id].generation = board.generation end
    if not include_counts then return nil end
    local filters: { { board_id: string, condition: domain.Condition } } = {}
    local digests: { [string]: string } = {}
    local context: reads.ReadContext = { admitted = {}, holders = {} }
    for _, board in ipairs(boards) do
        local perr = principals.resolve(board, context)
        if perr then return perr end
        local condition, cerr = query_sql.visibility(board, dialect)("i")
        if cerr or not condition then return cerr end
        filters[#filters + 1] = { board_id = board.board_id, condition = condition }
        digests[board.board_id] = board.digest
    end
    if #filters == 0 then return nil end
    local counted, cerr = database.with_snapshot(nil, function(tx: storage.Transaction): ({ domain.Row }?, error?)
        for _, board in ipairs(boards) do
            local used: { [string]: boolean } = {}
            if board.compiled.visibility then used[board.compiled.visibility.field] = true end
            local rebuilding, rebuild_err = board_meta.rebuilding(tx, board, used)
            if rebuild_err then return nil, rebuild_err end
            if rebuilding then return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true,
                message = "discovery counts await visibility indexes", details = { code = "projection_pending" } }) end
        end
        return item_index.board_counts(tx, filters)
    end)
    if cerr then return cerr end
    for _, row in ipairs(counted or {}) do
        local id, ierr = codec.need(row, "board_id")
        if ierr or not id then return ierr end
        if row.digest ~= digests[id] then
            return errors.new({ kind = errors.UNAVAILABLE, retryable = false, message = "board access rules changed during discovery", details = { code = "access_projection_changed" } })
        end
        for _, key in ipairs({ "item_count", "open_count", "completed_count", "trashed_count" }) do
            local count, err = codec.need_int(row, key)
            if err then return err end
            (summaries[id] :: { [string]: unknown })[key] = count
        end
    end
    return nil
end

-- readable returns a bounded page of readable boards in component id order.
function M.readable(limit: integer?, offset: integer?, ui_app: string?): ({ domain.BoardSummary }?, error?)
    local rows, err = component.query({ impl_ids = { consts.BOARD_IMPL }, access_mask = (component.ACCESS.READ :: integer),
        include = { meta = true, access = true }, meta = ui_app and { ui_app = ui_app } or nil,
        order_by = { field = "component_id", direction = "ASC" }, limit = limit or 50, offset = offset or 0 })
    if err then return nil, errors.wrap(err :: error, "board lookup failed") end
    local out: { domain.BoardSummary } = {}
    for _, raw in ipairs(type(rows) == "table" and (rows :: { unknown }) or {}) do
        if type(raw) ~= "table" then return nil, errors.new({ details = { code = "row_corrupt" }, kind = errors.INTERNAL, message = "board component row is malformed" }) end
        local row = raw :: component_types.ComponentRow
        local id = trim(row.component_id)
        if id ~= "" then
            local grants, gerr = access.describe(row.access_level)
            if gerr or not grants then return nil, gerr end
            local meta = row.meta or {}
            local properties = board_display.display(meta)
            out[#out + 1] = { board_id = id, access = grants, title = properties.title, description = properties.description, icon = properties.icon,
                ui_app = properties.ui_app ~= "" and properties.ui_app or nil,
                key_prefix = type(meta.key_prefix) == "string" and meta.key_prefix or nil,
                status = type(meta.status) == "string" and meta.status or nil }
        end
    end
    return out, nil
end

-- metadata reads the component metadata under the requested board grant.
function M.metadata(board_id: string, mask: integer): (domain.BoardMeta?, error?)
    local rows, err = component.query({ component_ids = { board_id }, impl_ids = { consts.BOARD_IMPL }, access_mask = mask,
        include = { meta = true }, limit = 1 })
    if err then return nil, err :: error end
    local row = rows and (rows :: { component_types.ComponentRow })[1]
    if not row then return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "board metadata access denied", details = { code = "board_access_denied" } }) end
    return board_display.display(row.meta or {}), nil
end

-- resolve answers the board a request addresses.
function M.resolve(explicit: string?): (string?, error?)
    local id = trim(explicit)
    if id ~= "" then return id, nil end
    local boards, err = M.readable()
    if not boards then return nil, err end
    if #boards == 1 then return boards[1].board_id, nil end
    if #boards == 0 then return nil, errors.new({ details = { code = "board_not_found" }, kind = errors.NOT_FOUND, message = "no board is available; create one first" }) end
    local named: { string } = {}
    for _, b in ipairs(boards) do named[#named + 1] = b.board_id .. " (" .. b.title .. ")" end
    return nil, errors.new({ kind = errors.CONFLICT, message = "several boards are available; pass board_id as one of: " .. table.concat(named, ", "),
        details = { code = "board_required", boards = named } })
end

return M
