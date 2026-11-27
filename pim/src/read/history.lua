-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local access = require("access")
local codec = require("codec")
local consts = require("consts")
local database = require("database")
local derived_repo = require("derived_repo")
local history = require("history")
local persist_types = require("persist_types")
local product_repo = require("product_repo")
local proposal_repo = require("proposal_repo")
local types = require("types")

local M = {}

local invalid = access.invalid
local with_snapshot = access.with_snapshot

-- history(catalog_id, { product?, before?, limit?, min_seq? }) pages the change
-- history newest first (spec 5.6). `before` is the `next` cursor of the previous
-- page; history outlives event retention because it reads the change rows.
function M.history(catalog_id: string, request: types.HistoryRequest?): (types.HistoryResult?, error?)
    local caller, access_err = access.reader(catalog_id)
    if access_err or not caller then return nil, access_err end
    local q: types.HistoryRequest = request or {}
    local limit = q.limit or consts.LIMITS.page_default
    if limit < 1 or limit > consts.LIMITS.page then return nil, invalid("limit must be 1.." .. consts.LIMITS.page) end
    if q.before ~= nil then
        local seq, n = history.cursor(tostring(q.before))
        if not seq or not n then return nil, invalid("before must be a history cursor") end
    end
    return with_snapshot(caller, function(tx: persist_types.Executor, catalog: types.CatalogState, _dialect: string): (types.HistoryResult?, error?)
        local subject: string? = nil
        local product_id: string? = nil
        local skus: { [string]: string | false } = {}
        local function product_not_found(): error
            return errors.new({ kind = errors.NOT_FOUND, message = "product not found", details = { code = "product_not_found" } })
        end
        if q.product then
            local ref: types.ProductRef = q.product :: types.ProductRef
            if type(ref.id) == "string" then
                product_id = ref.id
            elseif type(ref.sku) == "string" then
                local p, perr = product_repo.by_sku(tx, catalog_id, ref.sku)
                if perr then return nil, perr end
                if not p then return nil, product_not_found() end
                product_id = p.product_id
                skus[product_id] = p.sku
            else
                return nil, product_not_found()
            end
            subject = "p:" .. product_id
        end
        local page, err = history.page(tx, catalog_id, { subject = subject, before = q.before, limit = limit })
        if err or not page then return nil, err end
        local rows = page.rows
        if product_id and subject and #rows == 0 and skus[product_id] == nil then
            local p, perr = product_repo.get(tx, catalog_id, product_id)
            if perr then return nil, perr end
            if not p then
                local retained, herr = history.has_subject(tx, catalog_id, subject)
                if herr then return nil, herr end
                if not retained then return nil, product_not_found() end
            end
        end
        local by_id = catalog.compiled.by_id or {}
        local entries: { types.HistoryEntry } = {}
        for _, r in ipairs(rows) do
            local attr = r.attribute_id and by_id[r.attribute_id :: integer] or nil
            local sku: string? = nil
            if r.subject:sub(1, 2) == "p:" then
                local product_id = r.subject:sub(3)
                if skus[product_id] == nil then
                    local p, perr = product_repo.get(tx, catalog_id, product_id :: string)
                    if perr then return nil, perr end
                    skus[product_id] = p and p.sku or false
                end
                local cached = skus[product_id]
                if type(cached) == "string" then sku = cached end
            end
            entries[#entries + 1] = { seq = r.seq, n = r.n, subject = r.subject, sku = sku, kind = r.kind, attribute_id = r.attribute_id,
                attribute = attr and attr.code or nil, ctx = r.ctx, before = r.before, after = r.after, actor = r.actor,
                source = r.source, origin = r.origin, at = r.at }
        end
        return { entries = entries, next = page.next_cursor }, nil
    end, q.min_seq)
end

-- proposals(catalog_id, { status?, limit? }) lists proposals for review.
function M.proposals(catalog_id: string, request: types.ProposalsRequest?): (types.ProposalsResult?, error?)
    local caller, access_err = access.reader(catalog_id)
    if access_err or not caller then return nil, access_err end
    local q: types.ProposalsRequest = request or {}
    local limit = q.limit or consts.LIMITS.page_default
    if limit < 1 or limit > consts.LIMITS.page then return nil, invalid("limit must be 1.." .. consts.LIMITS.page) end
    local db, err = database.open()
    if not db then return nil, err end
    local list, lerr = proposal_repo.list(db, catalog_id, q.status, limit + 1, q.after)
    lerr = database.release(db, lerr)
    if lerr then return nil, lerr end
    local rows = list or {}
    local more = #rows > limit
    if more then table.remove(rows) end
    local last = rows[#rows]
    return { proposals = rows, next = last and { created_at = last.created_at, proposal_id = last.proposal_id } or q.after, has_more = more }, nil
end

-- links(catalog_id, { kind, target, after?, limit? }) lists the live products
-- whose values reference target, for every ref kind.
function M.links(catalog_id: string, request: types.LinksRequest): (types.LinksResult?, error?)
    local caller, access_err = access.reader(catalog_id)
    if access_err or not caller then return nil, access_err end
    local limit = request.limit or consts.LIMITS.page_default
    if limit < 1 or limit > consts.LIMITS.page then return nil, invalid("limit must be 1.." .. consts.LIMITS.page) end
    local after = request.after
    if after ~= nil and (type(after.product_id) ~= "string" or math.type(after.attribute_id) ~= "integer"
        or type(after.ctx) ~= "string" or type(after.path) ~= "string") then
        return nil, invalid("after must be a links cursor")
    end
    return with_snapshot(caller, function(tx: persist_types.Executor, catalog: types.CatalogState, dialect: string): (types.LinksResult?, error?)
        local rows, err = derived_repo.links(tx, dialect, catalog_id, request.kind, request.target, request.after, limit + 1)
        if err then return nil, err end
        local by_id = catalog.compiled.by_id or {}
        local items: { types.LinkRow } = {}
        for i = 1, math.min(#(rows or {}), limit) do
            local r: persist_types.Row = rows[i]
            local decoded, derr = codec.decode_row(r, { product_id = "text", sku = "text", attribute_id = "int", ctx = "text", path = "text" })
            if derr or not decoded then return nil, derr end
            r = decoded
            local attribute_id = (r.attribute_id :: integer)
            local attr = by_id[attribute_id]
            items[i] = { product_id = (r.product_id :: string), sku = (r.sku :: string), attribute_id = attribute_id,
                attribute = attr and attr.code or nil, ctx = (r.ctx :: string), path = (r.path :: string) }
        end
        local next_cursor: types.LinksCursor? = nil
        if #(rows or {}) > limit then
            local last = items[#items]
            next_cursor = { product_id = last.product_id, attribute_id = last.attribute_id, ctx = last.ctx, path = last.path }
        end
        return { items = items, next = next_cursor }, nil
    end)
end

return M
