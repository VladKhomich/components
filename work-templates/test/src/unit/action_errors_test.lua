-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local action = require("action")
local catalog_writer = require("catalog_writer")
local canonical = require("canonical")
local delivery_identity = require("delivery_identity")
local uuid = require("uuid")

local function delivery(board_id: string, version: string, occurrence: string, attempt: integer)
    local origin = "fixture-automation"
    local keys = delivery_identity.keys({ automation_id = origin, drive_key = "weekly" },
        { item_key = occurrence, dedup_key = occurrence, op = "upsert", attempt_generation = attempt })
    return { config = { board_id = board_id, template_id = "weekly", version = version },
        input = { overrides = { title = "Recurring result" } }, sink_op = "upsert",
        identity_key = keys.identity_key, idempotency_key = keys.idempotency_key, origin = origin }
end

return { run = test.run_cases(function()
    test.describe("Work Templates action errors", function()
        test.it("returns a structured action failure for native errors without a string code", function()
            local req = delivery("test-board", uuid.v4(), "occurrence", 0)
            local instantiate = catalog_writer.instantiate
            for _, err in ipairs({
                errors.new({ kind = errors.UNAVAILABLE, message = "Catalog unavailable", retryable = true }),
                errors.new({ kind = errors.UNAVAILABLE, message = "Catalog unavailable", retryable = true,
                    details = { code = 42, resource = "catalog" } }),
            }) do
                catalog_writer.instantiate = function() return nil, err end
                local ok, reply = pcall(action.write, req)
                catalog_writer.instantiate = instantiate
                test.is_true(ok)
                test.is_false(reply.success)
                test.eq(reply.error.kind, errors.UNAVAILABLE)
                test.eq(reply.error.message, "Catalog unavailable")
                test.is_true(reply.error.retriable)
                test.eq(reply.error.scope, "item")
                test.eq(reply.error.code, "template_action_failed")
                test.eq(reply.error.details.code, "template_action_failed")
                local details = err:details()
                if details then test.eq(reply.error.details.resource, details.resource) end
            end
        end)

        test.it("returns a structured action failure for missing template results", function()
            local req = delivery("test-board", uuid.v4(), "occurrence", 0)
            local instantiate = catalog_writer.instantiate
            for _, outcome in ipairs({ {}, { outcomes = {} }, { outcomes = { { op = 1, status = "applied" } } } }) do
                catalog_writer.instantiate = function()
                    return outcome.outcomes and { applied = true, outcomes = outcome.outcomes }, nil
                end
                local ok, reply = pcall(action.write, req)
                catalog_writer.instantiate = instantiate
                test.is_true(ok)
                test.is_false(reply.success)
                test.eq(reply.error.kind, errors.INTERNAL)
                test.eq(reply.error.code, "template_apply_missing")
            end
        end)

        test.it("returns a structured action failure when delivery hashing returns no key", function()
            local req = delivery("test-board", uuid.v4(), "occurrence", 0)
            local hash_delivery = canonical.hash
            canonical.hash = function() return nil, nil end
            local ok, reply = pcall(action.write, req)
            canonical.hash = hash_delivery
            test.is_true(ok)
            test.is_false(reply.success)
            test.eq(reply.error.kind, errors.INTERNAL)
            test.eq(reply.error.code, "template_delivery_invalid")
        end)
    end)
end) }
