-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local component = require("component")
local fixture = require("fixture")
local funcs = require("funcs")
local gateway = require("gateway")
local http_client = require("http_client")
local json = require("json")
local registry = require("registry")
local scoped = require("scoped")
local steps = require("steps")
local test = require("test")

local PLUGIN = "example.dispatch:plugin"
local SCOPE = "example.dispatch:by_code"
local SEARCH = "example.dispatch:search"
local OPERAND = "example.dispatch:code"
local FIELD_TYPE = "example.dispatch:dispatch_code"
local APP = "example.dispatch:app"
local PACK = "example.dispatch:pack"
local PROJECTION = "example.dispatch:delivery"
local TOOL = "example.dispatch.traits:normalize_code"
local EVENT = "example.dispatch.events:code.recorded"
local PORT = "example.dispatch.events:code_recorded_port"

local function find(rows: { steps.Map }, key: string, value: string): steps.Map?
    for _, row in ipairs(rows) do
        if row[key] == value then return row end
    end
    return nil
end

local function define()
    test.describe("independent Dispatch plugin", function()
        test.it("discovers the pack and UI app with contract admission alone", function()
            local admin = scoped.admin()
            test.is_nil((admin.call("declaration", { id = PLUGIN })))
            local board = scoped.board(admin)
            local options = steps.call(board, "schema_options", {})
            local plugin = assert(find(options.plugins, "plugin", PLUGIN), "Dispatch plugin is discoverable")
            test.eq(plugin.active, false)
            test.eq(assert(find(options.ui_apps, "id", APP)).title, "Dispatch")
            test.eq(assert(registry.get("example.dispatch.ui:board")).meta.tag_name, "example-dispatch-board")
            local asset = assert(http_client.request("GET", gateway.url("/example-dispatch/dispatch.js")))
            test.eq(asset.status_code, 200)
            test.is_true(asset.body:find("example-dispatch-board", 1, true) ~= nil)
            test.eq(assert(find(options.field_types, "id", FIELD_TYPE)).form, "text")
            local pack = assert(find(assert(admin.call("list_packs", {})).packs, "id", PACK))
            test.is_nil(pack.problem)
            local packed = scoped.board(admin, { key_prefix = fixture.fresh_prefix() }, PACK)
            local schema = steps.call(packed, "get_schema", {})
            test.eq(schema.pack.id, PACK)
            test.eq(schema.pack.version, pack.version)
            steps.call(packed, "update", { ui_app = APP })
            steps.wait_for_meta(packed.id, "publication of the Dispatch UI app", function()
                return steps.call(packed, "get_meta", {}).meta.ui_app == APP
            end)
            local boards = assert(admin.call("list", { ui_app = APP })).boards
            test.eq(boards[1].board_id, packed.id)
        end)

        test.it("runs its schema, guard, preparer, projection, query seams, tool and attachment port", function()
            local admin = scoped.admin()
            local board = scoped.board(admin)
            steps.call(board, "apply_schema", { plugin_configs = { [PLUGIN] = { code = "north" } }, declaration = {
                plugins = { { use = PLUGIN } }, scopes = { SCOPE, SEARCH },
                processes = { { id = "delivery", initial = "open",
                    states = { { id = "open", category = "started" }, { id = "sent", category = "completed" } },
                    transitions = { { id = "send", from = { "open" }, to = "sent",
                        guards = { "example.dispatch:has_code" }, preparer = "example.dispatch:prepare" } },
                } },
            } })
            steps.plugins_settled(board)
            local context = steps.call(board, "plugin_context", { plugin = PLUGIN })
            test.eq(context.lifecycle.state, "ready")
            test.not_nil(context.projections[PROJECTION])
            local field = assert(find(steps.call(board, "get_schema", {}).compiled.fields, "code", "dispatch_code"))
            test.eq(field.plugin, PLUGIN)
            test.eq(field.form, "text")
            local item = steps.create(board, "task", { title = "Parcel", dispatch_code = "north" })
            local missing = steps.create(board, "task", { title = "No route" })
            local function send(id: string): steps.Map
                local current = assert(steps.get(board, id))
                return steps.call(board, "apply", { key = "send-" .. id, expected_head = current.as_of,
                    ops = { { op = "transition", item = id, transition = "send", input = { title = "Sent parcel" } } },
                })
            end
            local denied = send(missing)
            test.is_false(denied.applied)
            test.eq(denied.outcomes[2].findings[1].code, "dispatch_code_required")
            test.eq(assert(steps.get(board, missing)).item.values.title, "No route")
            local committed = send(item)
            test.is_true(committed.applied)
            test.eq(#committed.outcomes, 2)
            local sent = assert(steps.get(board, item)).item
            test.eq(sent.state, "sent")
            test.eq(sent.values.title, "Sent parcel")

            local projections = steps.call(board, "contract_request", {
                contract = "kickside.core:threads", method = "list_projections",
                value = { thread_id = board.id },
            })
            local cursor = assert(find(projections.cursors, "kind", PROJECTION), "missing Dispatch cursor")
            steps.wait_for_job(cursor.job_id :: string, function(): boolean
                local projected = steps.call(board, "plugin_context", { plugin = PLUGIN }).projections[PROJECTION]
                return projected.last_seq >= committed.seq
            end)
            for _, selection in ipairs({
                { where = { match = "north" } },
                { scopes = { { id = SCOPE, where = { code = { eq = "north" } } } } },
                { where = { field = "dispatch_code", op = "eq",
                    value = { ["$operand"] = { id = OPERAND, config = { code = "north" } } } } },
            }) do
                local page = steps.call(board, "query", selection)
                test.eq(#page.items, 1)
                test.eq(page.items[1].id, item)
            end

            local placement = admin.http("POST", admin.route(board.id, "get_schema"), { include_extensions = true })
            test.eq(placement.status, 200, placement.raw)
            local badge = assert(find(placement.body.data.extensions, "id", "example.dispatch:badge"))
            test.eq(badge.slot, "card_badge")
            test.eq(badge.plugin, PLUGIN)

            local trait = assert(registry.get("kickside.work.traits:work")).data
            local executor = funcs.new():with_actor(admin.actor):with_scope(admin.scope)
            local contribution = assert(executor:call(trait.build_func_id, trait.prompt, { board_id = board.id }))
            test.not_nil(find(contribution.tools, "id", TOOL))
            test.eq(assert(executor:call(TOOL, { code = "NORTH" })).code, "north", "normalized tool code")
            local port = assert(registry.get(PORT)).data
            test.eq(port.binding, "example.dispatch:attachment")
            test.eq(port.event, EVENT)
            local catalog = admin.http("GET", "/api/automations/sources")
            test.eq(catalog.status, 200, catalog.raw)
            local source = assert(find(catalog.body.sources, "id", PORT), "Dispatch port is discoverable")
            test.eq(source.surface, "events")
            test.eq(source.config_schema.thread_id.class, "example.dispatch")
            local samples = admin.http("POST", "/api/automations/source-samples", {
                source = PORT, config = { thread_id = context.attachment_id }, limit = 10,
            })
            test.eq(samples.status, 200, samples.raw)
            test.eq(#samples.body.samples, 1)
            test.eq(samples.body.samples[1].code, "north")
            local read_attachment = { contract = "kickside.core:threads", method = "list_events",
                value = { thread_id = context.attachment_id, from_seq = 1, ascending = true, limit = 10 },
            }
            local events = steps.call(board, "contract_request", read_attachment)
            local fact = assert(find(events.events, "type", EVENT))
            local payload = assert(json.decode(fact.body :: string))
            test.eq(payload.code, "north", "recorded attachment code")
            local valid, validation_err = json.validate(assert(registry.get(EVENT)).data.schema, payload)
            test.is_true(valid, tostring(validation_err))
            local member = scoped.member()
            steps.call(board, "grant", { subject_id = member.id, mask = 3 })
            local raw, read_err = member.call("contract_request", read_attachment)
            test.is_nil(raw)
            test.eq(assert(read_err):kind(), errors.PERMISSION_DENIED)

            steps.archive_fields(board, { plugins = {}, scopes = {},
                processes = { { id = "delivery", initial = "open",
                    states = { { id = "open", category = "started" }, { id = "sent", category = "completed" } },
                    transitions = {} },
                },
            })
            local _, detached = board.call("plugin_context", { plugin = PLUGIN })
            test.eq(assert(detached):details().code, "plugin_inactive")
            steps.plugins_settled(board)
            local found = assert(component.list_system({ component_ids = { context.attachment_id }, limit = 1 }))[1]
            if found then test.not_nil(found.deleting_at) end
        end)
    end)
end

return { run = test.run_cases(define) }
