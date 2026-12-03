-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fold = require("fold")
local identity = require("identity")
local test = require("test")
local types = require("types")

local function define()
    test.describe("catalog fold domain", function()
        test.it("dispatches every folded event to its event kind", function()
            local expected = {
                ["schema.applied"] = "schema", ["rebuild.completed"] = "rebuild_completed", ["product.created"] = "created", ["product.changed"] = "product",
                ["product.moved"] = "product", ["product.checked"] = "checked", ["product.deleted"] = "product", ["product.restored"] = "product",
                ["product.purged"] = "product", ["product.released"] = "release",
                ["product.withdrawn"] = "withdraw", ["term.changed"] = "term",
                ["model.release_requested"] = "model_release", ["proposal.submitted"] = "proposal_submitted",
                ["proposal.decided"] = "proposal_decided", ["asset.reserved"] = "asset_reserved",
                ["assets.reaping"] = "assets_reaping", ["plugin.configured"] = "plugin_configured",
                ["plugin.rebuild"] = "plugin_rebuild",
            }
            local body = {}
            for name, kind in pairs(expected) do
                local event_type = "kickside.pim.events:" .. name
                test.eq(fold.KINDS[event_type], kind)
                local event = assert(fold.typed({ seq = 42, type = event_type, body = body }))
                test.eq(event.kind, kind)
                test.eq(event.seq, 42)
                test.eq(event.type, event_type)
                test.eq(event.body, body)
            end
            for event_type in pairs(fold.KINDS) do
                test.not_nil(expected[event_type:sub(#"kickside.pim.events:" + 1)])
            end
            test.is_nil(fold.typed({ seq = 43, type = "kickside.core.threads:note", body = body }))
        end)

        test.it("derives attachment ids and preserves pending removals when a plugin returns", function()
            local prior_id = assert(identity.attachment_id("catalog", "shelf:plugin", 1))
            test.eq(prior_id, "f7ffc306-e8a7-575a-8b8b-188c67ffa278")
            local desired: { [string]: types.PluginIntent } = {
                ["shelf:plugin"] = { active = true, generation = 1, seq = 2, attachment_id = prior_id,
                    removing = { "older" }, config = { label = "old" }, lifecycle = { state = "ready" } },
            }
            local removed = assert(fold.plugin_intents("catalog", desired, {}, 2, 3, nil))
            test.is_false(removed["shelf:plugin"].active)
            test.eq(removed["shelf:plugin"].seq, 3)
            test.eq(removed["shelf:plugin"].lifecycle.state, "pending")
            test.is_true(desired["shelf:plugin"].active)

            local enabled = { ["shelf:plugin"] = { use = "shelf:plugin" } }
            local restored = assert(fold.plugin_intents("catalog", removed, enabled, 3, 4,
                { ["shelf:plugin"] = { label = "from event" } }))
            local intent = restored["shelf:plugin"]
            test.is_true(intent.active)
            test.eq(intent.generation, 3)
            test.eq(intent.seq, 4)
            test.eq(intent.attachment_id, assert(identity.attachment_id("catalog", "shelf:plugin", 3)))
            test.is_true(intent.attachment_id ~= prior_id)
            local removing = assert(intent.removing)
            test.eq(#removing, 2)
            test.eq(removing[1], "older")
            test.eq(removing[2], prior_id)
            local previous_removing = assert(removed["shelf:plugin"].removing)
            test.eq(#previous_removing, 1)
            test.eq(previous_removing[1], "older")
            test.eq(intent.config.label, "from event")
            local continued = assert(fold.plugin_intents("catalog", restored, enabled, 4, 5, nil))
            test.eq(continued["shelf:plugin"], intent)
        end)
    end)
end

return { run = test.run_cases(define) }
