-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local evaluate = require("evaluate")
local resolve = require("resolve")
local search = require("search")
local types = require("types")
local values = require("values")
local domain_types = require("domain_types")

local M = {}

-- ItemRow is one item's generated row: system values, index values by column,
-- set keys by column, searchable text and flags by column.
-- row computes the generated row of one item from its lineage.
function M.row(compiled: types.Compiled, item: types.Product, lineage: types.Lineage,
    findings: { types.Finding }): (domain_types.ItemRow?, error?)
    local readiness, readiness_err = evaluate.item(compiled, item, lineage, findings)
    if not readiness then return nil, readiness_err end
    local columns = compiled.layout
    local by_id = compiled.by_id or {}
    local row: domain_types.ItemRow = { id = item.product_id, system = {}, values = {}, sets = {}, flags = {} }
    local open: { [string]: { types.Finding } } = {}
    for _, c in ipairs(columns.flags) do
        local findings = readiness[c.ctx]
        if findings then
            row.flags[c.column] = #findings == 0 and 1 or 0
            if #findings > 0 then open[c.ctx] = findings end
        end
    end
    local sku_fold, err = search.fold(item.sku)
    if not sku_fold then return nil, err end
    row.system = { root_id = item.root_id, family = item.family, status = item.status, version = item.version,
        updated_seq = item.updated_seq or 0, findings = values.canonical(open), sku_fold = sku_fold }
    for _, c in ipairs(columns.columns) do
        local attr = by_id[c.attribute_id]
        local r, resolve_err = resolve.resolve(compiled, item, lineage, attr, resolve.parse_ctx(c.ctx))
        if not r then return nil, resolve_err end
        if r.value ~= nil then
            local v: types.ColumnValue?
            local verr: error?
            if c.kind == "number" then
                v, verr = values.order(attr.form, values.scalar(r.value), attr.config)
            else
                v, verr = values.key(attr.form, values.scalar(r.value), attr.config)
            end
            if verr then return nil, errors.wrap(verr, attr.code .. " of " .. item.product_id .. " does not fit its index") end
            row.values[c.column] = v
        end
    end
    for _, c in ipairs(columns.sets) do
        local attr = by_id[c.attribute_id]
        local r, resolve_err = resolve.resolve(compiled, item, lineage, attr, resolve.parse_ctx(c.ctx))
        if not r then return nil, resolve_err end
        if r.value ~= nil then
            local keys = {}
            for _, member in ipairs(values.members(attr, r.value)) do
                local k, kerr = values.key(attr.form, member, attr.config)
                if kerr then return nil, errors.wrap(kerr, attr.code .. " of " .. item.product_id .. " does not fit its index") end
                if k then keys[#keys + 1] = k end
            end
            row.sets[c.column] = keys
        end
    end
    local text = {}
    for _, c in ipairs(columns.search) do
        local attr = by_id[c.attribute_id]
        local r, resolve_err = resolve.resolve(compiled, item, lineage, attr, resolve.parse_ctx(c.ctx))
        if not r then return nil, resolve_err end
        if r.value ~= nil then
            for _, member in ipairs(values.members(attr, r.value)) do
                if type(member) == "string" then text[#text + 1] = member end
            end
        end
    end
    row.text = table.concat(text, " ")
    return row, nil
end

return M
