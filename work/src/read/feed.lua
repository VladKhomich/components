-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local consts = require("consts")
local storage_types = require("storage_types")
local access = require("access")
local feeds = require("feeds")
local budget = require("budget")
local catalog = require("catalog")
local plugin_rows = require("plugin_rows")
local read_threads = require("read_threads")
local security = require("security")
local ctx = require("ctx")
local json = require("json")
local types = require("types")
local work = require("work")
local limits = require("limits")

local M = {}
local TOKEN_SCHEMA = assert(json.decode([==[{"type":"object","required":["projection_id","start_seq","bootstrapping"],"additionalProperties":false,"properties":{"projection_id":{"type":"string"},"start_seq":{"type":"integer"},"bootstrapping":{"type":"boolean"},"cursor":{"type":"object","properties":{"seq":{"type":"integer","minimum":0,"description":"Last sequence from WorkListChanges.next; preserve unchanged, or start with zero."},"item_id":{"type":"string","description":"Visible anchor item id from WorkListChanges.next, or an empty string; preserve unchanged."},"position":{"type":"string","maxLength":128,"description":"Opaque scan anchor when the last examined item was hidden; preserve unchanged."},"access":{"type":"string","description":"Access fingerprint from WorkListChanges.next; preserve unchanged to detect visibility changes."},"floor":{"type":"integer","minimum":0,"description":"Feed floor admitted at bootstrap; preserve the returned value unchanged."}},"additionalProperties":false,"required":["seq","item_id"],"description":"Continuation returned by the previous page of this method; omit to start at the beginning and reuse unchanged with the same filters."}}}]==])) :: work.JsonObject
function M.decode(token: string): (types.PluginFeedToken?, error?)
    local decoded, err = json.decode(token)
    if err then return nil, access.invalid("invalid plugin feed token") end
    local valid, verr = json.validate(TOKEN_SCHEMA, decoded)
    if verr or not valid then return nil, access.invalid("invalid plugin feed token") end
    return decoded :: types.PluginFeedToken, nil
end

local function binding_mismatch(): error
    return errors.new({ kind = errors.PERMISSION_DENIED, message = "state projection does not own this attachment",
        details = { code = "plugin_projection_binding" } })
end

function M.page(request: work.PluginFeedRequest): (work.PluginFeed?, error?)
    local actor = security.actor()
    local job_id = ctx.get("job_id")
    if not actor or actor:meta().component_id ~= request.board_id or type(job_id) ~= "string" then
        return nil, binding_mismatch()
    end

    local client, open_err = read_threads.open()
    if not client then return nil, open_err end
    local head, head_err = client:list_projections({ thread_id = request.board_id, limit = 1 })
    if head_err or not head then return nil, head_err end
    local raw, read_err = client:get_projection_cursor({
        thread_id = request.board_id, kind = request.kind, projection_key = consts.PLUGIN_PROJECTION_KEY_PREFIX .. request.plugin,
    })
    if read_err and read_err:kind() ~= errors.NOT_FOUND then return nil, read_err end
    local pair = raw :: types.ProjectionRegistration?
    if not pair or pair.projection.id ~= request.projection_id or pair.cursor.job_id ~= job_id then return nil, binding_mismatch() end
    local body = pair.projection.body
    if type(body) == "string" then
        local decoded, err = json.decode(body)
        if err then return nil, err end
        body = decoded :: work.JsonObject
    end
    local registration = body :: types.ProjectionBody
    local config = registration.worker_config
    if not config or config.board_id ~= request.board_id or config.plugin ~= request.plugin
        or config.attachment_id ~= request.attachment_id or config.input ~= "state" then
        return nil, binding_mismatch()
    end
    local settings, settings_err = limits.read()
    if settings_err or not settings then return nil, settings_err end
    local allowance, allowance_err = budget.start()
    if allowance_err or not allowance then return nil, allowance_err end
    local token: types.PluginFeedToken = { projection_id = pair.projection.id, start_seq = config.start_seq, bootstrapping = true }
    if request.token then
        local parsed, err = M.decode(request.token)
        if err or not parsed then return nil, err end
        if parsed.projection_id ~= token.projection_id or parsed.start_seq ~= token.start_seq then
            return nil, access.invalid("plugin feed token belongs to another registration")
        end
        token = parsed
    end
    local function read_page(cursor: work.ChangesCursor?): (work.ChangesResult?, error?)
        local page, err = access.projection_snapshot(request.board_id, allowance,
            function(tx: storage_types.Executor, board: work.Board, dialect: string): (work.ChangesResult?, error?)
                local row, rerr = plugin_rows.active(tx, request.board_id, request.plugin)
                if rerr then return nil, rerr end
                if not row then
                    return nil, errors.new({ kind = errors.NOT_FOUND, message = "plugin is inactive", details = { code = "plugin_inactive" } })
                end
                if row.attachment_id ~= request.attachment_id then return nil, binding_mismatch() end
                local manifest, merr = catalog.load(request.plugin)
                if merr or not manifest then return nil, merr end
                for _, projection in ipairs(manifest.projections) do
                    if projection.kind == request.kind and projection.input == "state" then
                        if not registration.meta or registration.meta.worker_ref ~= "func://" .. projection.worker then return nil, binding_mismatch() end
                        return feeds.projection_page(tx, board, dialect, cursor, settings.plugin_discovery_batch, allowance)
                    end
                end
                return nil, errors.new({ kind = errors.INVALID, message = "plugin declares no such state projection",
                    details = { code = "plugin_projection_invalid" } })
            end)
        if err or not page then return nil, err end
        return feeds.finish(request.board_id, cursor, page)
    end
    local page, err = read_page(token.cursor)
    if err or not page then return nil, err end
    local reset = page.gap ~= nil
    if reset then
        token.bootstrapping = true
        page, err = read_page(nil)
        if err or not page then return nil, err end
    end
    local bootstrap = token.bootstrapping
    local position = page.as_of :: integer
    token.cursor = page.next
    if not page.has_more and position >= token.start_seq then token.bootstrapping = false end
    local encoded, encode_err = json.encode(token)
    if encode_err or not encoded then return nil, encode_err end
    return { attachment_id = request.attachment_id, config = config.config, bootstrap = bootstrap, reset = reset,
        generation = page.generation :: integer, changes = page.items, token = encoded,
        done = not page.has_more and position >= (head :: { event_count: integer }).event_count }, nil
end

return M
