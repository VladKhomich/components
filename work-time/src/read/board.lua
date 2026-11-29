-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")
local work = require("work")
local security = require("security")
local identity = require("identity")
local config = require("config")
local input = require("input")
local M = {}

type Context = work.ReadStamp & {
    board_id: string, attachment_id: string, person_id: string, access: work.BoardAccess, settings: config.Config,
}
M.Context = Context

function M.context(board_id: string): (Context?, error?)
    local handle, open_err = client.board()
    if not handle then return nil, open_err end
    local context, err = handle:plugin_context({ board_id = board_id, plugin = "kickside.work.time:plugin" })
    if not context then return nil, err end
    local actor = security.actor()
    local person, principal_err = identity.principal_of_key(actor and actor:id())
    if principal_err or not person or person.kind ~= "user" then
        return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "Work Time requires an authenticated person",
            details = { code = "person_required" } })
    end
    if not context.attachment_id then return nil, input.missing() end
    return { board_id = board_id, attachment_id = context.attachment_id, person_id = person.id :: string,
        access = context.access, settings = config.effective(context.config or {}),
        as_of = context.as_of, generation = context.generation }, nil
end

function M.person_filter(ctx: Context, person: string?): (string?, error?)
    if ctx.settings.entry_visibility ~= "self" or ctx.access.admin then return person, nil end
    if person and person ~= ctx.person_id then
        return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "This board limits worklogs to your own entries",
            details = { code = "worklog_person_denied" } })
    end
    return ctx.person_id, nil
end

local function changed(): error
    return errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "The board changed during the Time read",
        details = { code = "access_projection_changed" } })
end

function M.item(ctx: Context, item: string?): (work.ItemView?, error?)
    if not item then return nil, nil end
    local handle, open_err = client.board()
    if not handle then return nil, open_err end
    local result, err = handle:get({ board_id = ctx.board_id, item = { id = item }, min_seq = ctx.as_of })
    if not result then
        if err and (err:details() or {}).code == "item_not_found" then return nil, input.missing() end
        return nil, err
    end
    if result.as_of ~= ctx.as_of or result.generation ~= ctx.generation then return nil, changed() end
    if result.item.life ~= "live" then return nil, input.missing() end
    return result.item, nil
end

function M.query(ctx: Context, where: work.Where, limit: integer, after: work.Cursor?): (work.QueryResult?, error?)
    local handle, open_err = client.board()
    if not handle then return nil, open_err end
    local result, err = handle:query({
        board_id = ctx.board_id, where = where, min_seq = ctx.as_of, limit = limit, after = after, order = { field = "id" },
    })
    if not result then return nil, err end
    if result.as_of ~= ctx.as_of or result.generation ~= ctx.generation then return nil, changed() end
    if result.reindexing or result.incomplete then
        return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "Work item selection is incomplete",
            details = { code = result.reindexing and "reindex_pending" or "time_selection_incomplete" } })
    end
    return result, nil
end

function M.items(ctx: Context, ids: { [string]: boolean }): ({ [string]: work.ItemView }?, error?)
    local keys: { string } = {}
    for id in pairs(ids) do keys[#keys + 1] = id end
    local items: { [string]: work.ItemView } = {}
    for first = 1, #keys, 200 do
        local batch: { string } = {}
        for i = first, math.min(first + 199, #keys) do batch[#batch + 1] = keys[i] end
        local page, err = M.query(ctx, { field = "id", op = "in", value = batch }, #batch)
        if not page then return nil, err end
        for _, item in ipairs(page.items) do items[item.id] = item end
    end
    return items, nil
end

return M
