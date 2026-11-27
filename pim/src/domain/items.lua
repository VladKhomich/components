-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local failure = require("failure")
local hash = require("hash")
local shape = require("shape")
local values = require("values")
local types = require("types")

local M = {}

function M.authorize_source(catalog: types.CatalogState, id: string?, actor: string): (types.Source?, error?)
    if id == nil then return nil, nil end
    local source = catalog.compiled.sources[id]
    if not source then return nil, failure.unknown_source(id) end
    if next(source.principals) and not source.principals[actor] then
        return nil, errors.new({ details = { code = "source_access_denied" }, kind = errors.PERMISSION_DENIED,
            message = "principal is not bound to source " .. source.id })
    end
    return source, nil
end

-- as_written is the product as the item leaves it: a copy carrying the patched
-- document and status, for checks to read before the state changes.
function M.as_written(p: types.Product, document: types.Document, status: string?): types.Product
    local out: { [string]: unknown } = {}
    for k, v in pairs(p :: { [string]: unknown }) do out[k] = v end
    out.document = document
    if status then out.status = status end
    return out :: types.Product
end

-- referenced_skus lists the skus the items address, so the command reads their
-- stored holders in one statement.
function M.referenced_skus(list: { types.ApplyItem }): { string }
    local out: { string } = {}
    local function add(ref: unknown)
        if type(ref) == "table" then
            local sku = (ref :: { [string]: unknown }).sku
            if type(sku) == "string" then out[#out + 1] = sku end
        end
    end
    for _, item in ipairs(list) do
        if type(item) == "table" then
            add(item.product)
            if type(item.create) == "table" then add((item.create :: { [string]: unknown }).parent) end
            if type(item.move) == "table" then add((item.move :: { [string]: unknown }).parent) end
        end
    end
    return out
end

function M.fail(outcome: types.OutcomeStatus, message: string, detail: types.FindingDetail?): types.Outcome
    local d: types.FindingDetail = detail or {}
    local finding: types.Finding = { message = message, attribute = d.attribute, holder = d.holder, version = d.version,
        product_id = d.product_id, code = d.code, set = d.set, check = d.check, context = d.context }
    return { outcome = outcome, findings = { finding } }
end

-- copy_document copies the coordinate maps a patch rewrites; cells and their
-- values stay shared and are replaced whole.
function M.copy_document(d: types.Document): types.Document
    local out: types.Document = {}
    for id, coords in pairs(d) do
        local c: types.Coordinates = {}
        for ctx, cell in pairs(coords) do c[ctx] = cell end
        out[id] = c
    end
    return out
end

-- coerce turns term codes into term references for term-typed attributes.
function M.coerce(attr: types.Attribute, raw: unknown): unknown
    if attr.config.target ~= "term" then return raw end
    local function one(v: unknown): unknown
        if type(v) == "string" then return { ref = { "term", attr.vocabulary .. ":" .. v } } end
        return v
    end
    if attr.cardinality == "one" then return one(raw) end
    local length = shape.array_length(raw)
    if length == nil then return raw end
    local members = raw :: { unknown }
    local out: { unknown } = {}
    for i = 1, length do out[i] = one(members[i]) end
    return out
end

function M.axis_key(compiled: types.Compiled, family: types.Family, level: integer, document: types.Document): (string?, string?)
    local axes = family.levels[level + 1].axes
    if #axes == 0 then return nil, nil end
    local parts: { string } = {}
    for _, code in ipairs(axes) do
        local attr = compiled.attributes[code] :: types.Attribute
        local cell = (document[tostring(attr.id)] or {})[""]
        if not cell or cell.p == nil then return nil, code .. " is a variation axis and must be provided" end
        local key = values.key(attr.form, values.scalar(cell.p), attr.config) or ""
        parts[#parts + 1] = #key .. ":" .. key
    end
    return tostring(hash.sha256(table.concat(parts, "|"))), nil
end

return M
