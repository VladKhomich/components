-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")
local database = require("database")
local funcs = require("funcs")
local types = require("types")
local channel = require("channel")
local time = require("time")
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

local function exec(statement: string, params: { unknown })
    local db = assert(database.open())
    local _, err = db:execute(statement, params)
    db:release()
    assert(not err, tostring(err))
end

local function product(h: fixture.Handle, id: string): types.Product?
    local db = assert(database.open())
    local p, err = database.product(db, h.id, id)
    db:release()
    assert(not err, tostring(err))
    return p
end

-- run_owner runs one retention pass for h's catalog and waits until the
-- projection covers everything the pass appended.
type OwnerResult = { success: boolean, deleted: integer, needs_continue: boolean? }

local function start_owner(h: fixture.Handle): funcs.Future
    local db = assert(database.open())
    assert(database.set_retention_position(db, { catalog_id = h.id, inclusive = 1, product_after = "" }))
    db:release()
    return assert(funcs.new():async("kickside.pim.jobs:owner", {}))
end

local function finish_owner(h: fixture.Handle, pass: funcs.Future): OwnerResult
    local response = pass:response()
    local selected = channel.select({ response:case_receive(), time.after("30s"):case_receive() })
    assert(selected.channel == response, "retention pass did not finish")
    local payload, err = pass:result()
    assert(not err, tostring(err))
    local out = assert(payload):data()
    assert(out.success == true, tostring(out.error))
    local settled, serr = h.call("settle", {})
    assert(not serr and settled.done == true, tostring(serr))
    return out :: OwnerResult
end

local function run_owner(h: fixture.Handle): OwnerResult
    return finish_owner(h, start_owner(h))
end

return { trash = trash, restore = restore, exec = exec, product = product, run_owner = run_owner,
    start_owner = start_owner, finish_owner = finish_owner }
