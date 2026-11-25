-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local references = require("references")
local types = require("types")
local values = require("values")

local M = {}

type RefRow = { attribute_id: integer, ctx: string, path: string, kind: string, target: string }
type UniqueRow = { attribute_id: integer, key: string }

type Usage = { [integer]: types.AttributeUsage }
M.Usage = Usage

-- usage_delta adds a product's change of held and incompatible attributes to the batch.
function M.usage_delta(usage: Usage, before: Usage, after: Usage)
    local zero: types.AttributeUsage = { products = 0, key_violations = 0, order_violations = 0 }
    local function add(id: integer, previous: types.AttributeUsage, current: types.AttributeUsage)
        local products = current.products - previous.products
        local keys = current.key_violations - previous.key_violations
        local orders = current.order_violations - previous.order_violations
        if products == 0 and keys == 0 and orders == 0 then return end
        local delta = usage[id] or { products = 0, key_violations = 0, order_violations = 0 }
        delta.products = delta.products + products
        delta.key_violations = delta.key_violations + keys
        delta.order_violations = delta.order_violations + orders
        usage[id] = delta
    end
    for id, previous in pairs(before) do add(id, previous, after[id] or zero) end
    for id, current in pairs(after) do if not before[id] then add(id, zero, current) end end
end

function M.derived_rows(compiled: types.Compiled, product: types.Product): ({ RefRow }?, { UniqueRow }?, error?)
    local refs: { RefRow } = {}
    local uniques: { UniqueRow } = {}
    local by_id = compiled.by_id or {}
    for key, coords in pairs(product.document) do
        local attr = by_id[math.tointeger(tonumber(key)) or 0]
        if attr then
            for ctx, cell in pairs(coords) do
                if cell.p ~= nil then
                    for _, occurrence in ipairs(references.collect(attr, cell.p)) do
                        local ref = occurrence.value.ref
                        refs[#refs + 1] = { attribute_id = attr.id, ctx = ctx, path = occurrence.path,
                            kind = ref[1], target = ref[2] }
                    end
                    if attr.unique then
                        local k, kerr = values.key(attr.form, values.scalar(cell.p), attr.config)
                        if kerr then return nil, nil, errors.wrap(kerr, attr.code .. " of " .. product.product_id .. " has no unique key") end
                        if k then uniques[#uniques + 1] = { attribute_id = attr.id, key = k } end
                    end
                end
            end
        end
    end
    return refs, uniques, nil
end

return M
