-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")
local database = require("database")
local types = require("types")
local function trash(h: fixture.Handle, sku: string): string
    local found = h.call("get", { product = { sku = sku } })
    local out, err = h.call("apply", { items = { { product = { sku = sku }, expect_version = found.product.version, delete = true } } })
    assert(not err, tostring(err))
    assert(out.outcomes[1].outcome == "updated" and out.outcomes[1].trashed == true, out.outcomes[1].outcome)
    return found.product.product_id
end

local function restore(h: fixture.Handle, id: string): types.Outcome
    local db = assert(database.open())
    local p = assert(database.product(db, h.id, id))
    db:release()
    local out, err = h.call("apply", { items = { { product = { id = id }, expect_version = p.version, restore = true } } })
    assert(not err, tostring(err))
    return (out :: types.ApplyResult).outcomes[1]
end

local function product(h: fixture.Handle, id: string): types.Product?
    local db = assert(database.open())
    local p, err = database.product(db, h.id, id)
    db:release()
    assert(not err, tostring(err))
    return p
end

return { trash = trash, restore = restore, product = product }
