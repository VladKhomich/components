-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local json = require("json")
local bounds = require("bounds")

local ROW_BYTES = 4194304
local PRODUCT_BYTES = 2457600
local CHECKED_BYTES = 983040
local PROPOSAL_BYTES = 1638400
local PREFIX = "kickside.pim.events:"
local BOUNDS = {
    ["schema.applied"] = ROW_BYTES,
    ["product.created"] = PRODUCT_BYTES,
    ["product.changed"] = PRODUCT_BYTES,
    ["product.moved"] = PRODUCT_BYTES,
    ["product.restored"] = PRODUCT_BYTES,
    ["product.checked"] = CHECKED_BYTES,
    ["proposal.submitted"] = PROPOSAL_BYTES,
    ["proposal.decided"] = ROW_BYTES,
    ["term.changed"] = ROW_BYTES,
    ["model.release_requested"] = ROW_BYTES,
    ["product.released"] = ROW_BYTES,
    ["product.withdrawn"] = ROW_BYTES,
    ["plugin.configured"] = ROW_BYTES,
    ["plugin.rebuild"] = ROW_BYTES,
    ["asset.reserved"] = ROW_BYTES,
    ["assets.reaping"] = ROW_BYTES,
    ["product.deleted"] = ROW_BYTES,
    ["product.purged"] = ROW_BYTES,
}

local function refused(err: error?, code: string)
    local failure = assert(err, "expected " .. code)
    test.eq(failure:kind(), errors.INVALID)
    test.eq((failure:details() or {}).code, code)
end

local function define()
    test.describe("catalog event size bounds", function()
        for kind, limit in pairs(BOUNDS) do
            test.it(kind .. " accepts the byte boundary and refuses one byte over", function()
                local name = PREFIX .. kind
                local body = { content = "" }
                local event = { type = name, subject = "boundary", body = body,
                    external = { external_source = "pim-boundary", external_id = "boundary" } }
                local overhead = #name + #"boundary" + #"user" + #"application/json" + #"pim-boundary" + #"boundary"
                local body_limit = math.min(limit, ROW_BYTES - overhead)
                local padding = body_limit - #assert(json.encode(body))
                body.content = string.rep("\1", padding // 6) .. string.rep("a", padding % 6)
                test.eq(#assert(json.encode(body)), body_limit)
                test.is_nil(bounds.check({ event }))
                body.content = body.content .. "a"
                local oversize = bounds.check({ event })
                refused(oversize, kind == "schema.applied" and "schema_too_large" or "event_too_large")
            end)
        end

        test.it("refuses an oversized compiled schema during preview, apply and creation", function()
            local h = fixture.catalog({ bare = true })
            local declaration = { aspects = { { namespace = "example", attributes = {
                { code = "large", type = "kickside.pim.types:text", default = string.rep("\1", 100000) },
            } } } }
            local _, preview = h.call("plan_schema", { declaration = declaration })
            refused(preview, "schema_too_large")
            local _, apply = h.call("apply_schema", { declaration = declaration })
            refused(apply, "schema_too_large")
            local _, create = h.call("create", { idempotency_key = "large-schema", declaration = declaration })
            refused(create, "schema_too_large")
            test.eq(#fixture.events(h), 1)
            assert(h.call("create", { idempotency_key = "large-schema" }))
        end)

        test.it("rejects an entire oversized batch before reserving its key", function()
            local h = fixture.catalog({ bare = true })
            local request = { idempotency = { namespace = "size", key = "batch" },
                items = { { product = { sku = "a" }, create = {} }, { product = { sku = "b" }, create = {} } },
                provenance = { content = string.rep("\1", 430000) } }
            local _, err = h.call("apply", request)
            refused(err, "event_too_large")
            test.eq(#fixture.events(h), 1)
            request.provenance = {}
            test.is_true(assert(h.call("apply", request)).applied)
            test.eq(#fixture.events(h), 3)
        end)
    end)
end

return { run = test.run_cases(define) }
