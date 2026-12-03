-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local access = require("access")
local base64 = require("base64")
local codec = require("codec")
local failure = require("failure")
local index_query = require("index_query")
local json = require("json")
local layout = require("layout")
local persist_types = require("persist_types")
local plugin_shape = require("plugin_shape")
local plugins = require("plugins")
local product_repo = require("product_repo")
local release_repo = require("release_repo")
local resolve = require("resolve")
local schema = require("schema")
local scopes = require("scopes")
local types = require("types")
local read_types = require("read_types")

local M = {}

local with_snapshot = access.with_snapshot

local function pending_indexes(catalog: types.CatalogState): { [string]: boolean }
    local pending: { [string]: boolean } = {}
    for _, c in ipairs(catalog.pending_columns) do pending[c] = true end
    return pending
end

-- readiness reads an item's readiness from its generated row, as the fold
-- computed it: one entry per requirement set the row holds a flag for, with
-- the open findings of that set.
local function readiness(tx: persist_types.Executor, catalog: types.CatalogState, item: types.Product): ({ [string]: { types.Finding } }?, error?)
    local active, layout_err = layout.active(catalog)
    if not active then return nil, layout_err end
    local row, err = layout.read_row(tx, active, item.product_id)
    if err then return nil, err end
    if not row then return nil, failure.corrupt("item " .. item.product_id .. " has no generated row") end
    local decoded, oerr = codec.decode_row(row, { findings = "json" })
    if oerr or not decoded then return nil, oerr end
    local open = decoded.findings :: { [string]: { types.Finding } }
    local out: { [string]: { types.Finding } } = {}
    local pending = pending_indexes(catalog)
    for _, c in ipairs(catalog.compiled.layout.flags) do
        if not pending[c.column] and row[c.column] ~= nil then out[c.ctx] = open[c.ctx] or {} end
    end
    return out, nil
end

function M.live_product(tx: persist_types.Executor, catalog_id: string, ref: types.ProductRef): (types.Product?, error?)
    local p: types.Product?
    local err: error?
    if type(ref.id) == "string" then p, err = product_repo.get(tx, catalog_id, ref.id)
    elseif type(ref.sku) == "string" then p, err = product_repo.by_sku(tx, catalog_id, ref.sku)
    else return nil, failure.invalid("product id or sku required") end
    if err then return nil, err end
    if not p or p.state ~= "live" then
        return nil, failure.product_not_found()
    end
    return p, nil
end

-- get(catalog_id, { product = {id|sku}, context? }) -> product, values resolved for context
function M.get(catalog_id: string, request: types.GetRequest): (types.GetResult?, error?)
    local caller, access_err = access.reader(catalog_id)
    if access_err or not caller then return nil, access_err end
    local ref: types.ProductRef = request and request.product or {}
    return with_snapshot(caller, function(tx: persist_types.Executor, catalog: types.CatalogState, _dialect: string): (types.GetResult?, error?)
        local p, err = M.live_product(tx, catalog_id, ref)
        if err or not p then return nil, err end
        local compiled = catalog.compiled
        local cerr = schema.check_context(compiled.dimensions, request.context)
        if cerr then return nil, cerr end
        local lineage, lerr = product_repo.lineage(tx, catalog_id, p)
        if lerr or not lineage then return nil, lerr end
        local view: { [string]: types.ResolvedValue } = {}
        for code, attr in pairs(compiled.attributes) do
            local r, resolve_err = resolve.resolve(compiled, p, lineage, attr, request.context)
            if not r then return nil, resolve_err end
            if r.state ~= "not_applicable" then
                view[code] = { state = r.state, value = r.value, source = r.source, ctx = r.ctx,
                    owner = r.owner and r.owner.product_id or nil }
            end
        end
        local pubs, perr = release_repo.publications(tx, catalog_id, p.product_id)
        if perr or not pubs then return nil, perr end
        local publications: { types.PublicationState } = {}
        for i, pub in ipairs(pubs) do publications[i] = { channel = pub.channel, release_id = pub.release_id, state = pub.state } end
        local ready: { [string]: { types.Finding } }? = nil
        if p.is_item == 1 then
            local rerr: error?
            ready, rerr = readiness(tx, catalog, p)
            if rerr then return nil, rerr end
        end
        return { product = { product_id = p.product_id, sku = p.sku, family = p.family, parent_id = p.parent_id,
            root_id = p.root_id, level = p.level, is_item = p.is_item == 1, version = p.version, status = p.status },
            values = view, readiness = ready,
            release_id = p.release_id, publications = publications }, nil
    end, request and request.min_seq)
end

-- anchor reads the live product a hierarchy filter names.
local function anchor(tx: persist_types.Executor, catalog_id: string, ref: types.ProductRef): (types.Product?, error?)
    local p: types.Product?
    local aerr: error?
    if ref.id then p, aerr = product_repo.get(tx, catalog_id, ref.id :: string)
    elseif ref.sku then p, aerr = product_repo.by_sku(tx, catalog_id, ref.sku :: string) end
    if aerr then return nil, aerr end
    if not p or p.state ~= "live" then return nil, failure.product_not_found("hierarchy anchor not found") end
    return p, nil
end

local function building(what: string): error
    return errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = what .. " is being rebuilt; retry once rebuilding ends", details = { code = "index_rebuilding" } })
end

-- field_resolver maps a filter or sort field to the generated column that holds
-- it; a column being rebuilt is unavailable until the rebuild ends.
local function field_resolver(compiled: types.Compiled, pending: { [string]: boolean }): types.Resolver
    return function(code: string, ctx: types.Ctx?): (types.Target?, error?)
        local attr = compiled.attributes[code]
        if not attr then return nil, failure.invalid("unknown attribute " .. tostring(code)) end
        local key, kerr = schema.ctx_key(compiled.dimensions, attr.scope, ctx)
        if kerr then return nil, kerr end
        local shape: types.ValueShape = { form = attr.form, cardinality = "one", config = attr.config }
        local coerce: ((unknown) -> unknown)? = nil
        if attr.config.target == "term" then
            local vocabulary = attr.vocabulary
            coerce = function(raw: unknown): unknown
                if type(raw) == "string" then return { ref = { "term", tostring(vocabulary) .. ":" .. raw } } end
                return raw
            end
        end
        for _, c in ipairs(compiled.layout.columns) do
            if c.attribute_id == attr.id and c.ctx == key then
                if pending[c.column] then return nil, building("the index of " .. code) end
                return { column = c.column, kind = c.kind, set = false, shape = shape, coerce = coerce }, nil
            end
        end
        for _, c in ipairs(compiled.layout.sets) do
            if c.attribute_id == attr.id and c.ctx == key then
                if pending[c.column] then return nil, building("the index of " .. code) end
                return { column = c.column, kind = c.kind, set = true, shape = shape, coerce = coerce }, nil
            end
        end
        return nil, failure.invalid(code .. " is not indexed in that context")
    end
end

local function query_token(cursor: types.Cursor): (string?, error?)
    local key = cursor.v
    local wire: types.QueryPosition = { id = cursor.id }
    if type(key) == "number" then
        wire.decimal = tostring(key)
    else
        wire.key = key
    end
    local encoded, err = json.encode(wire)
    if err or not encoded then return nil, err end
    return base64.encode(encoded), nil
end

local function query_position(token: types.QueryToken): types.Cursor?
    local raw = base64.decode(token)
    local decoded = raw and json.decode(raw)
    if type(decoded) ~= "table" then return nil end
    local wire = decoded :: { [string]: unknown }
    if type(wire.id) ~= "string" or wire.id == "" then return nil end
    for key in pairs(wire) do
        if key ~= "id" and key ~= "key" and key ~= "decimal" then return nil end
    end
    if wire.decimal ~= nil then
        if wire.key ~= nil or type(wire.decimal) ~= "string" or not wire.decimal:match("^%-?%d+$") then return nil end
        local number = tonumber(wire.decimal)
        if not number or math.type(number) ~= "integer" then return nil end
        return { id = wire.id, v = number :: integer }
    end
    if wire.key ~= nil and type(wire.key) ~= "string" then return nil end
    return { id = wire.id, v = wire.key :: string? }
end

-- query(catalog_id, { where?, text?, family?, status?, sort?, limit?, after?, count? })
-- where is a filter tree (kickside.pim.persist:tree).
function M.query(catalog_id: string, request: types.QueryRequest?): (types.QueryResult?, error?)
    local caller, access_err = access.reader(catalog_id)
    if access_err or not caller then return nil, access_err end
    local q: types.QueryRequest = request or {}
    local limit = q.limit or types.LIMITS.page_default
    local after: types.Cursor? = nil
    if q.after then
        after = query_position(q.after)
        if not after then return nil, failure.invalid("after must be a PIMQuery continuation") end
    end
    local candidates: { persist_types.Candidates } = {}
    local stamp: { as_of: integer, generation: integer }? = nil
    local requested = q.scopes or {}
    if #requested > 0 then
        -- Release the host read connection before calling the plugin.
        local view, view_err = with_snapshot(caller, function(_tx: persist_types.Executor, catalog: types.CatalogState, _dialect: string): (read_types.ScopeView?, error?)
            return { compiled = catalog.compiled }, nil
        end, q.min_seq)
        if view_err or not view then return nil, view_err end
        local compiled = view.compiled
        local seams, scope_err = plugins.seams()
        if scope_err or not seams then return nil, scope_err end
        for _, sq in ipairs(requested) do
            local claim, conflict = plugins.seam(seams, sq.id)
            if conflict then return nil, conflict end
            if not claim or not claim.scope then return nil, failure.invalid("unknown scope " .. sq.id, { code = "unknown_scope", entry = sq.id }) end
            local scope = claim.scope
            if not compiled.scopes[sq.id] then
                return nil, failure.invalid("scope " .. sq.id .. " is not adopted by this catalog", { code = "scope_not_adopted" })
            end
            if not compiled.plugins[claim.owner] then
                return nil, failure.invalid("scope " .. sq.id .. " has no active owner", { code = "unknown_scope", entry = sq.id })
            end
            if not caller.allows(scope.access) then
                return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "scope " .. sq.id .. " needs " .. scope.access .. " access",
                    details = { code = "scope_access_denied", scope = sq.id } })
            end
            local params_err = plugin_shape.scope_params(scope, sq.where or {})
            if params_err then return nil, params_err end
        end
        local observed = { as_of = view.as_of :: integer, generation = view.generation :: integer }
        stamp = observed
        for _, sq in ipairs(requested) do
            local ids, match_err = scopes.candidates(sq.id, { catalog_id = catalog_id, stamp = observed, params = sq.where or {}, limit = 200 }, 5000)
            if match_err or not ids then return nil, match_err end
            candidates[#candidates + 1] = { kind = "ids", ids = ids }
        end
    end
    return with_snapshot(caller, function(tx: persist_types.Executor, catalog: types.CatalogState, dialect: string): (types.QueryResult?, error?)
        if stamp and (catalog.applied_seq ~= stamp.as_of or catalog.generation ~= stamp.generation) then
            return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "catalog changed during scope matching",
                details = { code = "scope_snapshot_changed" } })
        end
        local compiled = catalog.compiled
        local channel = q.published and q.published.channel
        if channel and not compiled.channels[channel] then
            return nil, failure.invalid("unknown channel " .. channel, { code = "unknown_channel", channel = channel })
        end
        local pending = pending_indexes(catalog)
        local item_filter: persist_types.ItemFilter = { family = q.family, status = q.status }
        if q.root then
            local root, rerr = anchor(tx, catalog_id, q.root :: types.ProductRef)
            if rerr or not root then return nil, rerr end
            if root.level ~= 0 then return nil, errors.new({ kind = errors.INVALID,
                message = "root filter names " .. root.sku .. ", which is not a root product",
                details = { code = "not_a_root_product" } }) end
            item_filter.root_id = root.product_id
        end
        if q.parent then
            local parent, perr = anchor(tx, catalog_id, q.parent :: types.ProductRef)
            if perr or not parent then return nil, perr end
            item_filter.parent_id = parent.product_id
        end
        local conditions = index_query.conditions(catalog_id, item_filter)
        if q.published then
            conditions[#conditions + 1] = index_query.published_condition(catalog_id, channel)
        end
        if q.ready then
            local column: string? = nil
            for _, c in ipairs(compiled.layout.flags) do
                if c.ctx == q.ready.set then column = c.column end
            end
            if not column then return nil, failure.invalid("unknown requirement set " .. tostring(q.ready.set)) end
            if pending[column :: string] then return nil, building("readiness of " .. tostring(q.ready.set)) end
            conditions[#conditions + 1] = index_query.ready_condition(column :: string, q.ready.value == true)
        end
        local resolve_field = field_resolver(compiled, pending)
        if type(q.text) == "string" and q.text ~= "" then
            for _, c in ipairs(compiled.layout.search) do
                if pending[c.column] then return nil, building("text search") end
            end
        end
        local columns: { types.Attribute }? = nil
        if q.columns ~= nil then
            columns = {}
            for _, code in ipairs(q.columns) do
                local attr = compiled.attributes[code]
                if not attr then return nil, failure.invalid("unknown column " .. tostring(code)) end
                columns[#columns + 1] = attr
            end
            local cerr = schema.check_context(compiled.dimensions, q.context)
            if cerr then return nil, cerr end
        end
        local page: types.ItemQuery = { where = q.where, text = q.text, sort = q.sort, after = after,
            count = q.count and types.LIMITS.count or nil, scan = types.LIMITS.scan }
        local generated, layout_err = layout.of(catalog.item_table, compiled.layout)
        if not generated then return nil, layout_err end
        local plan, berr = index_query.plan(caller, generated, dialect, page, resolve_field, candidates,
            conditions, { "version", "status", "family" })
        if berr or not plan then return nil, berr end
        local rows, total, estimated, stopped, ierr = index_query.items(tx, plan, limit)
        if ierr or not rows then return nil, ierr end
        local out: { types.QueryItem } = {}
        for i = 1, math.min(#rows, limit) do
            local r: persist_types.Row = rows[i]
            local decoded, derr = codec.decode_row(r, { product_id = "text", sku = "text", version = "int", status = "text", family = "text" })
            if derr or not decoded then return nil, derr end
            r = decoded
            out[i] = { product_id = (r.product_id :: string), sku = (r.sku :: string), version = (r.version :: integer),
                status = (r.status :: string), family = (r.family :: string) }
        end
        if columns then
            local cache: { [string]: types.Product } = {}
            for _, item in ipairs(out) do
                local p, perr = product_repo.load(tx, catalog_id, cache, item.product_id :: string)
                if perr then return nil, perr end
                if p then
                    local lineage, lerr = product_repo.lineage(tx, catalog_id, p, cache)
                    if lerr or not lineage then return nil, lerr end
                    local values: { [string]: types.Value } = {}
                    for _, attr in ipairs(columns) do
                        local res, resolve_err = resolve.resolve(compiled, p, lineage, attr, q.context)
                        if not res then return nil, resolve_err end
                        if res.value ~= nil then values[attr.code] = res.value end
                    end
                    item.values = values
                end
            end
        end
        local position = stopped or (#rows > limit and index_query.cursor_of(rows[limit], plan.sort_column) or nil)
        local next_token: types.QueryToken?
        if position then
            local token, token_err = query_token(position)
            if token_err then return nil, token_err end
            next_token = token
        end
        return { items = out, after = next_token,
            total = total, estimated = estimated, incomplete = stopped ~= nil or nil }, nil
    end, q.min_seq)
end

-- explain(catalog_id, { product, attr, context? }) shows how a value resolved:
-- the candidate contexts in order, the resolution, and the readiness findings.
function M.explain(catalog_id: string, request: types.ExplainRequest): (types.ExplainResult?, error?)
    local caller, access_err = access.reader(catalog_id)
    if access_err or not caller then return nil, access_err end
    return with_snapshot(caller, function(tx: persist_types.Executor, catalog: types.CatalogState, _dialect: string): (types.ExplainResult?, error?)
        local compiled = catalog.compiled
        local attr = compiled.attributes[request.attr]
        if not attr then return nil, failure.invalid("unknown attribute " .. request.attr) end
        local cerr = schema.check_context(compiled.dimensions, request.context)
        if cerr then return nil, cerr end
        local p, err = M.live_product(tx, catalog_id, request.product)
        if err or not p then return nil, err end
        local lineage, lerr = product_repo.lineage(tx, catalog_id, p)
        if lerr or not lineage then return nil, lerr end
        local r, resolve_err = resolve.resolve(compiled, p, lineage, attr, request.context)
        if not r then return nil, resolve_err end
        local candidates, candidate_err = resolve.candidates(compiled, attr, request.context)
        if not candidates then return nil, candidate_err end
        local findings: { [string]: { types.Finding } }? = nil
        if p.is_item == 1 then
            local ferr: error?
            findings, ferr = readiness(tx, catalog, p)
            if ferr then return nil, ferr end
        end
        return { attribute = attr.code, candidates = candidates,
            resolution = { state = r.state, value = r.value, source = r.source, ctx = r.ctx, owner = r.owner and r.owner.product_id or nil },
            findings = findings }, nil
    end)
end

return M
