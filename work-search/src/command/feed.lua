-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_client = require("board_client")
local db = require("db")
local index_repo = require("index_repo")
local text = require("text")
local work = require("work")
local types = require("types")
local uuid = require("uuid")

local PLUGIN = "kickside.work.search:plugin"
local PROJECTION = "kickside.work.search:items"

local function pending(code: string, message: string): error
    return errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = message, details = { code = code } })
end

local function attachment_unavailable(): error
    return errors.new({ kind = errors.NOT_FOUND, retryable = false, message = "Work Search attachment is unavailable",
        details = { code = "search_attachment_unavailable" } })
end

local function index_page(tx: db.Transaction, sqlite: boolean, target: types.Generation, page: work.PluginFeed): error?
    local documents: { types.Document } = {}
    for _, change in ipairs(page.changes) do
        if change.op == "delete" then
            local _, err = index_repo.remove(tx, sqlite, target.id, change.item_id)
            if err then return err end
        else
            local key = change.key :: string
            documents[#documents + 1] = { item_id = change.item_id, item_key = key, source_seq = change.updated_seq,
                content = text.content(target.scope, key, change.values) }
        end
    end
    local _, err = index_repo.put_page(tx, sqlite, target.id, documents)
    return err
end

local function run(input: types.ProjectionRequest): (types.ProjectionResult?, error?)
    local config = input.projection.body.worker_config
    local id = input.thread_id
    if config.plugin ~= PLUGIN or config.board_id ~= id or input.projection.kind ~= PROJECTION then
        return nil, errors.new({ kind = errors.INVALID, message = "invalid search projection registration",
            details = { code = "search_projection_invalid" } })
    end
    local attachment = config.attachment_id
    local board, open_err = board_client.board()
    if open_err or not board then return nil, open_err end
    local schema, err = board:get_schema({ board_id = id })
    if err or not schema then return nil, err end
    local scope = text.configured(schema.declaration.scopes or {})
    local state, load_err = db.with_db(function(ex: db.Executor): (types.State?, error?)
        return index_repo.load(ex, attachment)
    end)
    if load_err then return nil, load_err end
    if not state or state.deleting then return nil, attachment_unavailable() end
    local current = state.building or state.active
    local same = current and current.schema == schema.generation and current.scope == scope
        and current.registration == config.start_seq
    local page: work.PluginFeed? = nil
    if scope and not state.retired and (not state.building or same) then
        local request: work.PluginFeedRequest = { board_id = id, plugin = PLUGIN, kind = PROJECTION,
            attachment_id = attachment, projection_id = input.projection.id, token = same and state.token or nil }
        local feed_err
        page, feed_err = board:plugin_feed(request)
        if feed_err or not page then return nil, feed_err end
        if page.generation ~= schema.generation or page.attachment_id ~= attachment then
            return nil, pending("search_projection_changed", "search projection source changed during the page read")
        end
    end

    return db.with_tx(function(tx: db.Transaction, sqlite: boolean): (types.ProjectionResult?, error?)
        local held, lock_err = index_repo.lock_state(tx, attachment, id)
        if lock_err then return nil, lock_err end
        if not held or held.deleting then return nil, attachment_unavailable() end
        if held.revision ~= state.revision then
            return nil, pending("search_projection_changed", "search projection changed before the page committed")
        end
        local result: types.ProjectionResult = { last_seq = input.range.from_seq - 1 }
        if held.retired then
            local drained, drain_err = index_repo.drain(tx, sqlite, held.retired)
            if drain_err then return nil, drain_err end
            if drained then held.retired = nil end
        elseif held.building and (not same or (page and page.reset)) then
            held.retired, held.building, held.token = held.building.id, nil, nil
        elseif not scope then
            if not held.active then return { last_seq = input.range.to_seq }, nil end
            held.retired, held.active, held.token = held.active.id, nil, nil
        else
            if not page then return nil, pending("search_projection_changed", "search page is unavailable") end
            if not same or page.reset then
                held.building = { id = (uuid.v4()), schema = page.generation, scope = scope, registration = config.start_seq }
            end
            local target = (held.building or held.active) :: types.Generation
            local fold_err = index_page(tx, sqlite, target, page)
            if fold_err then return nil, fold_err end
            held.token = page.token
            if held.building and page.done then
                held.retired = held.active and held.active.id
                held.active, held.building = held.building, nil
            end
            result.patch = { token = page.token }
            if page.done and not held.retired then result.last_seq = input.range.to_seq end
        end
        local _, save_err = index_repo.save(tx, attachment, held)
        if save_err then return nil, save_err end
        return result, nil
    end)
end

return { run = run }
