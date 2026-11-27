-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- The host owns durable feed positions and bootstrap state.
local access = require("access")
local feeds = require("feeds")
local database = require("database")
local plugins = require("plugins")
local plugin_shape = require("plugin_shape")
local threads = require("threads")
local consts = require("consts")
local json = require("json")
local types = require("types")
local persist_types = require("persist_types")
local values=require("values")
local failure=require("failure")
local M = {}
type Token = { projection_id: string, start_seq: integer, cursor: types.ChangesCursor?, bootstrapping: boolean }
type Body = { worker_config: { start_seq: integer }, token: string? }
local TOKEN_SCHEMA = { type = "object", required = { "projection_id", "start_seq", "bootstrapping" }, additionalProperties = false,
    properties = { projection_id = { type = "string" }, start_seq = { type = "integer" }, bootstrapping = { type = "boolean" },
        cursor = { type = "object", required = { "seq", "product_id" }, additionalProperties = false,
            properties = { seq = { type = "integer", minimum = 0 }, product_id = { type = "string" },
                expiry_floor = { type = "integer", minimum = 0 } } } } }

function M.decode(token: string): (Token?, error?)
    local decoded, err = json.decode(token)
    if err then return nil, access.invalid("invalid plugin feed token") end
    local valid, verr = json.validate(TOKEN_SCHEMA, decoded)
    if verr or not valid then return nil, access.invalid("invalid plugin feed token") end
    return decoded :: Token, nil
end

function M.page(catalog_id: string, request: types.PluginFeedRequest): (types.PluginFeed?, error?)
    local caller, aerr = access.reader(catalog_id)
    if aerr or not caller then return nil, aerr end
    local client,terr=threads.open()
    if terr or not client then return nil,terr end
    local head,herr=threads.find(client, catalog_id)
    if herr then return nil,herr end
    if not head then return nil,errors.new({kind=errors.NOT_FOUND,message="catalog thread is absent",details={code="catalog_not_found"}}) end
    local plugin, perr = plugins.load(request.plugin)
    local declared: types.PluginProjection?=nil
    if plugin then
        for _,p in ipairs(plugin.projections or {}) do if p.kind==request.kind and p.input=="state" then declared=p end end
    end
    local pair: types.ProjectionCursor?=nil
    local registration_error: error?=nil
    local body: Body?=nil
    local host_position = 0
    if declared then
        local raw,rerr=threads.get_projection_cursor(client, {thread_id=catalog_id,kind=request.kind,projection_key="kickside.pim.plugin:"..request.plugin})
        registration_error=rerr
        pair=raw
        if pair then
            local decoded: unknown=pair.projection.body
            if type(decoded)=="string" then
                local out,jerr=json.decode(decoded)
                if jerr then registration_error=failure.corrupt("stored plugin projection body is malformed","body") else decoded=out end
            end
            body=decoded :: Body?
        end
    end
    -- The native cursor also covers facts the catalog model filters out. Capture
    -- its position before opening the snapshot that will serve the feed page.
    if pair and not registration_error then
        local native, err = threads.get_projection_cursor(client, { thread_id = catalog_id, kind = consts.PROJECTION_KIND })
        if err then
            registration_error = err
        else
            local cursor = native and native.cursor
            local position = cursor and math.tointeger(cursor.last_seq)
            if position then host_position = position
            else registration_error = failure.corrupt("catalog cursor position is malformed", "last_seq") end
        end
    end
    local result,_,serr=database.with_snapshot(catalog_id,function(tx: persist_types.Executor,catalog: types.CatalogState,dialect: string): (types.PluginFeed?,error?)
    local intent = catalog.plugin_state[request.plugin]
    if not intent or not intent.active then
        return nil, errors.new({ kind = errors.NOT_FOUND, message = "plugin is inactive", details = { code = "plugin_inactive" } })
    end
    if perr or not plugin then return nil,perr end
    if not declared then return nil,errors.new({kind=errors.INVALID,retryable=false,message="plugin declares no such state projection",details={code="plugin_projection_invalid"}}) end
    if registration_error then return nil,registration_error end
    if not pair then return nil,failure.corrupt("projection registration is missing","projection") end
    local config, merr = plugin_shape.config(plugin, nil, intent.config)
    if merr then return nil, merr end
    if type(body)~="table" or type(body.worker_config)~="table" then return nil,failure.corrupt("stored plugin projection config is malformed","worker_config") end
    local registration=body.worker_config :: types.JsonObject
    local token:Token={projection_id=pair.projection.id,start_seq=body.worker_config.start_seq,bootstrapping=true}
    if request.token then
        local parsed,err=M.decode(request.token)
        if err or not parsed then return nil,err end
        if parsed.projection_id~=token.projection_id or parsed.start_seq~=token.start_seq then return nil,access.invalid("plugin feed token belongs to another registration") end
        token=parsed
    end
    if registration.start_seq~=intent.seq or not values.equal(registration.config,intent.config) or registration.attachment_id~=intent.attachment_id or registration.revision~=declared.revision then
        return nil,errors.new({kind=errors.UNAVAILABLE,retryable=true,message="plugin registration differs from captured intent",details={code="plugin_registration_pending"}})
    end
    local page, ferr = feeds.changes_snapshot(tx,dialect,catalog,{cursor=token.cursor},200)
    if ferr or not page then return nil, ferr end
    local gap = page.gap
    if gap then
        token.bootstrapping = true
        page, ferr = feeds.changes_snapshot(tx,dialect,catalog,{},200)
        if ferr or not page then return nil, ferr end
    end
    local covered = math.max(catalog.applied_seq, host_position)
    local bootstrap = token.bootstrapping
    local caught_up = not page.has_more and catalog.rebuild_after == nil
    token.cursor = page.next
    if caught_up and covered >= token.start_seq then token.bootstrapping = false end
    local encoded, eerr = json.encode(token)
    if eerr or not encoded then return nil, eerr end
    return { attachment_id = intent.attachment_id :: string, config = config :: types.JsonObject, bootstrap = bootstrap,
        gap = gap, changes = page.items, token = encoded, done = caught_up and covered >= head.event_count }, nil
    end)
    return result,serr
end
return M
