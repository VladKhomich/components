-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")

type Map = { [string]: unknown }

local M = { ALL = 8 }

local ROWS: { Map } = {
    { color = "moss", size = 10, at = "2026-01-01T00:00:00Z", tags = { "a", "b" } },
    { color = "moss", size = 20, at = "2026-02-01T00:00:00Z", tags = { "a" } },
    { color = "moss-green", size = 30, at = "2026-03-01T00:00:00Z", tags = { "c" } },
    { color = "slate", size = 40, at = "2026-04-01T00:00:00Z", tags = { "c" } },
    { color = "slate", size = 50, tags = { "d" } },
    { color = "dark 100% _slate", size = 60, tags = {} },
    { tags = { "a" } },
    { tags = {} },
}

function M.catalog(): fixture.Handle
    local h = fixture.catalog({ bare = true })
    assert(h.call("apply_schema", { declaration = { aspects = { { namespace = "test", attributes = {
        { code = "color", type = "kickside.pim.types:text", index = "key" },
        { code = "size", type = "kickside.pim.types:integer", index = "number" },
        { code = "at", type = "kickside.pim.types:datetime", index = "key" },
        { code = "tags", type = "kickside.pim.types:text", cardinality = "set", index = "key" },
    } } } } }))
    local items = {}
    for i, row in ipairs(ROWS) do
        local set = {}
        for field, value in pairs(row) do
            if field ~= "tags" or #value > 0 then
                set[#set + 1] = { attr = "test." .. field, value = value }
            end
        end
        items[i] = { product = { sku = "r" .. i }, create = {}, set = set }
    end
    local out = assert(h.call("apply", { items = items }))
    for _, item in ipairs(out.outcomes) do assert(item.outcome == "created", tostring(item.message)) end
    return h
end

function M.run(h: fixture.Handle, where: Map): (string?, error?)
    local result, err = h.call("query", { where = where, limit = 50 })
    if err then return nil, err end
    local names = {}
    for i, product in ipairs(result.items) do names[i] = product.sku end
    table.sort(names)
    return table.concat(names, ","), nil
end

function M.ids(h: fixture.Handle, where: Map): string
    local names, err = M.run(h, where)
    return assert(names, tostring(err))
end

function M.leaf(field: string, op: string, value: unknown): Map
    return { field = "test." .. field, op = op, value = value }
end

return M
