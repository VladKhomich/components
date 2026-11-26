-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local scoped = require("scoped")
local funcs = require("funcs")
local security = require("security")
local threads = require("threads")
local trash = require("trash_fixture")
local types = require("types")
local writer = require("writer")

local function apply(input: { catalog_id: string, request: types.ApplyRequest }): (types.ApplyResult?, error?)
    return writer.apply(input.catalog_id, input.request)
end

local function purge(input: { catalog_id: string, product_id: string, version: integer }): (boolean?, error?)
    local client, err = threads.open()
    if err or not client then return nil, err end
    local subject = "p:" .. input.product_id
    local seq, append_err = threads.append(client, input.catalog_id, { {
        type = "kickside.pim.events:product.purged", subject = subject,
        body = { product_id = input.product_id },
    } }, { subject = subject, version = input.version })
    if append_err and threads.mismatch(append_err, "version_mismatch") then return false, nil end
    if append_err then return nil, append_err end
    return seq ~= nil, nil
end

local function define()
    test.describe("catalog command order", function()
        test.it("rejects an oversized apply batch before checking catalog write access", function()
            local h = fixture.catalog({ bare = true })
            local other = scoped.member()
            local _, denied = other.call("apply", { items = { { product = { sku = "new" }, create = {} } } }, h.id)
            test.eq(assert(denied, "the probe expected a native denial"):kind(), errors.PERMISSION_DENIED)
            local items = {}
            for i = 1, 501 do items[i] = { product = { sku = "item-" .. i }, create = {} } end
            local scope = assert(security.new_scope({ assert(security.policy("app:user")) }))
            local executor = funcs.new():with_actor(other.actor):with_scope(scope)
            local _, invalid = executor:call("app:apply_command_shape", { catalog_id = h.id, request = { items = items } })
            test.eq(assert(invalid):kind(), errors.INVALID)
            test.eq((invalid:details() or {}).code, "invalid_request")
        end)

        test.it("keeps a restored product when a purge uses the version sampled while trashed", function()
            local h = fixture.catalog({ bare = true })
            assert(h.call("apply", { items = { { product = { sku = "restored" }, create = {} } } }))
            local id = trash.trash(h, "restored")
            local scanned = assert(trash.product(h, id))
            test.eq(scanned.state, "trashed")
            test.eq(trash.restore(h, id).outcome, "updated")
            local out, err = h.executor:call("app:purge_scanned_product", {
                catalog_id = h.id, product_id = id, version = scanned.version,
            })
            test.is_nil(err, tostring(err))
            test.eq(out, false)
            local live = assert(h.call("get", { product = { id = id } })).product
            test.eq(live.version, scanned.version + 1)
        end)

        test.it("returns the committed proposal even when public metadata is unavailable", function()
            local h = fixture.catalog({ bare = true })
            local applied = assert(h.call("apply", { items = { { product = { sku = "meta" }, create = {} } } }))
            local proposal, err = h.call("propose", { items = {
                { product = { id = applied.outcomes[1].product_id }, status = "active" },
            } })
            assert(proposal, tostring(err))
            test.eq(proposal.status, "pending")
            local pending = assert(h.call("list_proposals", {}))
            test.eq(pending.proposals[1].proposal_id, proposal.proposal_id)
        end)
    end)
end

return { run = test.run_cases(define), purge = purge, apply = apply }
