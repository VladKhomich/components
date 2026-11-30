-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")
local registry = require("registry")
local contract = require("contract")
local http_client = require("http_client")
local gateway = require("gateway")

type Map = steps.Map
local PLUGIN = "example.shelf:plugin"
local SCOPE = "example.shelf:shelved"
local PROJECTION = "example.shelf:membership"
local TOOL = "example.shelf.traits:suggest_label"

local function enable(board: fixture.Handle)
    steps.call(board, "apply_schema", { declaration = {
        plugins = { { use = PLUGIN } },
        scopes = { SCOPE },
        processes = { { id = "delivery", initial = "open",
            states = { { id = "open", category = "started" }, { id = "shelved", category = "completed" } },
            transitions = { { id = "shelve", from = { "open" }, to = "shelved", guards = { "example.shelf:require_label" } } },
        } },
    } })
end

local function catch_up(board: fixture.Handle): Map
    local context: Map = {}
    steps.wait_for("Example Shelf registration", function(): boolean
        context = steps.call(board, "plugin_context", { plugin = PLUGIN })
        return context.lifecycle.state == "ready" and context.projections[PROJECTION] ~= nil
    end)
    local caught = steps.call(board, "contract_request", {
        contract = "kickside.core:threads", method = "catch_up_projection",
        value = { thread_id = board.id, kind = PROJECTION, projection_key = "kickside.work.plugin:" .. PLUGIN,
            target_seq = context.as_of, max_ticks = 40 },
    })
    test.is_true(caught.done)
    return context
end

local function define()
    test.describe("Example Shelf plugin", function()
        test.it("discovers and activates an independently installed plugin with a schema guard and state projection", function()
            local board = fixture.board({ tools = true })
            local found = false
            for _, option in ipairs(steps.call(board, "schema_options", {}).plugins) do
                if option.plugin == PLUGIN then
                    test.eq(option.title, "Example Shelf")
                    test.eq(option.active, false)
                    found = true
                end
            end
            test.is_true(found, "Example Shelf is discoverable through the Work contract")
            enable(board)

            local owner: unknown
            for _, field in ipairs(steps.call(board, "get_schema", {}).compiled.fields) do
                if field.code == "shelf_label" then owner = field.plugin end
            end
            test.eq(owner, PLUGIN)

            local shelved = steps.create(board, "task", { title = "Put away the spare cables" })
            local ordinary = steps.create(board, "task", { title = "Keep the charger available" })
            local refused = steps.one(board, { op = "transition", item = shelved, transition = "shelve" })
            test.eq(refused.status, "denied")
            test.eq(refused.findings[1].code, "shelf_label_required")
            test.eq(steps.one(board, { op = "set", item = shelved, values = { shelf_label = "North" } }).status, "applied")
            test.eq(steps.one(board, { op = "transition", item = shelved, transition = "shelve" }).status, "applied")

            local context = catch_up(board)
            local query = { scopes = { { id = SCOPE } }, min_seq = context.as_of }
            local selection = steps.call(board, "query", query)
            test.eq(#selection.items, 1)
            test.eq(selection.items[1].id, shelved)
            test.eq(steps.one(board, { op = "delete", item = shelved }).status, "applied")
            catch_up(board)
            test.eq(#steps.call(board, "query", query).items, 0)
            test.eq(steps.one(board, { op = "restore", item = shelved }).status, "applied")
            catch_up(board)
            test.eq(steps.call(board, "query", query).items[1].id, shelved)
            test.eq(assert(steps.get(board, ordinary)).item.state, "open")

            local trait = assert(registry.get("kickside.work.traits:work_readonly")).data
            local contribution = assert(board.executor:call(trait.build_func_id, trait.prompt, { board_id = board.id }))
            test.eq(contribution.tools[1].id, TOOL)
            test.eq(assert(board.executor:call(TOOL, { label = "  North  " })).label, "North")

            steps.archive_fields(board, { plugins = {}, scopes = {},
                processes = { { id = "delivery", initial = "open",
                    states = { { id = "open", category = "started" }, { id = "shelved", category = "completed" } },
                    transitions = { { id = "shelve", from = { "open" }, to = "shelved", guards = {} } },
                } },
            })
            local attachment = context.attachment_id :: string
            steps.plugins_settled(board)
            steps.deleted(attachment, "Example Shelf owned rows and attachment")
            local binding = assert(assert(contract.get("kickside.work:scope")):open(SCOPE))
            local raw = assert(binding:match({ board_id = board.id, stamp = { as_of = context.as_of, generation = context.generation },
                params = table.create(0, 1), limit = 10 }))
            test.eq(#raw.ids, 0)
            local _, err = board.call("plugin_context", { plugin = PLUGIN })
            test.eq(assert(err):details().code, "plugin_inactive")
        end)

        test.it("publishes a card placement and batches summaries under the caller’s access", function()
            local owner, reader, outsider = scoped.admin(), scoped.member(), scoped.outsider()
            local board = scoped.board(owner)
            enable(board)
            assert(board.call("grant", { subject_id = reader.id, mask = 1 }))
            local context = catch_up(board)
            test.not_nil(context.attachment_id)
            local item = steps.create(board, "task", { title = "Spare cables", shelf_label = "North" })
            local other_board = scoped.board(owner)
            local other_item = steps.create(other_board, "task", { title = "On another board" })
            local schema = reader.http("POST", reader.route(board.id, "get_schema"), { include_extensions = true })
            test.eq(schema.status, 200, schema.raw)
            local placement = schema.body.data.extensions[1]
            test.eq(placement.id, "example.shelf:badge")
            test.eq(placement.plugin, PLUGIN)
            test.eq(placement.slot, "card_badge")
            test.eq(placement.tag, "example-shelf-badge")
            test.eq(placement.target, "item:task")
            test.eq(placement.summary.method, "POST")
            local asset = assert(http_client.request("GET", gateway.url("/example-shelf/badge.js")))
            test.eq(asset.status_code, 200, "Shelf badge asset")
            test.is_true(asset.body:find(placement.tag, 1, true) ~= nil)
            local declaration = assert(http_client.request("GET", gateway.url("/example-shelf/_index.yaml")))
            test.eq(declaration.status_code, 404, "Shelf asset mount is limited to its bundle")

            local route = "/api" .. placement.summary.path:gsub("{board}", board.id)
            local payload = { items = { item, other_item } }
            local summary = reader.http("POST", route, payload)
            test.eq(summary.status, 200, summary.raw)
            test.eq(#summary.body.data.items, 1)
            test.eq(summary.body.data.items[1].item, item)
            test.eq(summary.body.data.items[1].badge, "shelf")
            test.eq(outsider.http("POST", route, payload).status, 403)

            steps.call(board, "apply_schema", { declaration = { fields = {
                { code = "shelf_label", access = { read = { { user = owner.id } } } },
            } } })
            local redacted = reader.http("POST", route, { items = { item } })
            test.eq(redacted.status, 200, redacted.raw)
            test.eq(#redacted.body.data.items, 0)
        end)
    end)
end

return { run = test.run_cases(define) }
