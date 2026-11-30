-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local actors = require("actors")
local gateway = require("gateway")
local funcs = require("funcs")
local contract = require("contract")
local security = require("security")
local uuid = require("uuid")
local json = require("json")
local http_client = require("http_client")
local time = require("time")
local process = require("process")
local channel = require("channel")

type Map = { [string]: unknown }
local PACK = "kickside.work.kanban:pack"
local APP = "kickside.work.kanban:board_app"
local PLANNING = "kickside.work.planning:plugin"
local SEARCH = "kickside.work.search:plugin"
local BOARDS = "/api/v1/work/boards"
local SCOPE = "?ui_app=kickside.work.kanban%3Aboard_app&include_counts=false"
local ISSUE_TYPES = { "epic", "story", "task", "bug", "sub_task" }

local function session(role: string)
    local actor = role == "admin" and actors.admin() or role == "member" and actors.member() or actors.outsider()
    local scope = actors.scope(actor)
    local tokens = assert(security.token_store("kickside.users.security:tokens"))
    local token = assert(tokens:create(actor, scope, { expiration = "10m" }))
    tokens:close()
    local executor = funcs.new():with_actor(actor):with_scope(scope:with(assert(security.policy("app:caller_only"))))
    return {
        id = actor:id(),
        http = function(method: string, path: string, input: Map?): (number, Map, string)
            local response, err = http_client.request(method, gateway.url(path), {
                body = input and json.encode(input),
                headers = { Authorization = "Bearer " .. token, ["Content-Type"] = "application/json" },
            })
            assert(response, tostring(err))
            return response.status_code, (json.decode(response.body) or {}) :: Map, response.body
        end,
        call = function(op: string, input: Map, board_id: string?): (unknown, error?)
            return executor:call("app:work_call", { op = op, request = input, board_id = board_id })
        end,
    }
end

local function checked(value: unknown, err: error?): Map
    assert(value, err and (tostring(err) .. " " .. json.encode(err:details() or {})) or "missing result")
    return value :: Map
end

local function ok(status: number, body: Map): Map
    test.eq(status, 200, json.encode(body))
    return body.data :: Map
end

local function draft(title: string): Map
    return { idempotency_key = (uuid.v4()), title = title, pack = PACK, version = "1.0.0", starter = false }
end

local function apply(owner, board: string, op: Map): Map
    local reply = ok(owner.http("POST", BOARDS .. "/" .. board .. "/apply", { ops = { op }, mode = "atomic" }))
    return reply.outcomes[1] :: Map
end

local function create_item(owner, board: string, issue_type: string, values: Map, parent: string?): string
    local reply = apply(owner, board, { op = "create", type = issue_type, values = values, parent = parent })
    test.eq(reply.status, "applied", json.encode(reply))
    return reply.item :: string
end

local function await_attachment(owner, board: string, plugin: string, deadline): Map
    local listener = "kickside.core.jobs:lease_release_listener"
    local inbox = assert(process.listen("kickside.jobs.lease_released"))
    assert(process.registry.register(listener, nil, process.registry.CONSISTENT))
    local timer = time.after(deadline:sub(time.now()))
    local request = { plugin = plugin }
    local context = checked(owner.call("plugin_context", request, board))
    while context.lifecycle.state ~= "ready" do
        local selected = channel.select({ inbox:case_receive(), timer:case_receive() })
        if selected.channel == timer then break end
        local locator = selected.value.owner_locator
        if locator and locator.kind == "component" and locator.id == board then
            context = checked(owner.call("plugin_context", request, board))
        end
    end
    assert(process.registry.unregister(listener, process.registry.CONSISTENT))
    process.unlisten(inbox)
    test.eq(context.lifecycle.state, "ready", plugin .. " attachment readiness")
    return context
end

local function await_search(owner, board: string): integer
    local deadline = time.now():utc():add(10 * time.SECOND)
    local context = await_attachment(owner, board, SEARCH, deadline)
    local caught = checked(owner.call("catch_up_projection", {
        thread_id = board, kind = "kickside.work.search:items", projection_key = "kickside.work.plugin:" .. SEARCH,
        target_seq = context.as_of, deadline = deadline:format("2006-01-02T15:04:05.000000000Z"), max_ticks = 1000,
    }, board))
    test.is_true(caught.done)
    return caught.ticks :: integer
end

local function define()
    test.describe("Kanban over Work", function()
        test.it("uses active passwordless Users accounts for Kanban members", function()
            local member = session("member")
            local users = assert(assert(contract.get("kickside.users:user_provisioning")):open())
            local found = assert(users:get_user({ identifier = member.id }))
            test.is_true(found.ok, found.error)
            test.eq(found.user.status, "active")
            test.is_false(found.user.has_password)
            test.is_false(found.user.provisioning_pending)
        end)

        test.it("creates the Kanban pack without activating plugins or declaring planning periods", function()
            local owner = session("admin")
            local board = ok(owner.http("POST", BOARDS, {
                idempotency_key = (uuid.v4()), title = "Independent Kanban", pack = PACK, version = "1.0.0",
            })).board_id :: string
            local schema = ok(owner.http("POST", BOARDS .. "/" .. board .. "/get_schema", {}))
            for _, kind in ipairs(schema.compiled.item_types) do
                test.is_true(kind.id ~= "sprint" and kind.id ~= "milestone", kind.id)
            end
            for _, plugin in ipairs(schema.plugins) do test.eq(plugin.active, false) end
        end)

        test.it("serves its bundle on the host-supplied HTTP service", function()
            local member = session("member")
            local path = "/kickside-work-kanban/wippy-meta.json"
            local status, manifest = member.http("GET", path)
            test.eq(status, 200)
            test.eq(manifest.wippy.tagName, "kickside-work-kanban")
        end)

        test.it("discovers only authorized registrations and gives board creation its own capability", function()
            local admin = session("admin")
            local member = session("member")
            local outside = session("outsider")
            local catalog = ok(admin.http("GET", "/api/v1/work/packs"))
            test.eq(catalog.can_create_board, true)
            test.eq(ok(member.http("GET", "/api/v1/work/packs")).can_create_board, false)
            local pack
            for _, entry in ipairs(catalog.packs) do if entry.id == PACK then pack = entry end end
            test.eq(assert(pack).version, "1.0.0")
            test.is_nil(pack.problem)
            local app = checked(member.call("registry_get", { id = APP }))
            test.eq(app.meta.page, "/work-kanban/board")
            test.eq(#app.meta.packs, 1)
            test.eq(app.meta.packs[1], PACK)
            test.is_nil(outside.call("registry_get", { id = APP }))
            test.eq(member.http("POST", BOARDS, draft("Denied")), 403)
        end)

        test.it("creates an empty board by replay-safe request and discovers it by exact UI app and ACL", function()
            local admin = session("admin")
            local member = session("member")
            local request = draft("Delivery")
            local first = ok(admin.http("POST", BOARDS, request))
            local board = first.board_id :: string
            local replay = ok(admin.http("POST", BOARDS, request))
            test.eq(replay.board_id, board)
            test.eq(replay.replayed, true)
            local second = ok(admin.http("POST", BOARDS, draft("Operations"))).board_id :: string
            local first_page = ok(admin.http("GET", BOARDS .. SCOPE .. "&limit=1"))
            test.eq(#first_page.boards, 1)
            test.not_nil(first_page.next)
            test.eq(first_page.boards[1].ui_app, APP)
            test.is_nil(first_page.boards[1].item_count)
            local next_page = ok(admin.http("GET", BOARDS .. SCOPE .. "&limit=1&after=" .. first_page.next))
            test.eq(#next_page.boards, 1)
            test.is_true(next_page.boards[1].board_id ~= first_page.boards[1].board_id)
            local before = ok(member.http("GET", BOARDS .. SCOPE))
            test.eq(#before.boards, 0)
            checked(admin.call("grant", { subject_id = member.id, mask = 1 }, board))
            local reader = ok(member.http("GET", BOARDS .. SCOPE)).boards
            test.eq(#reader, 1)
            test.eq(reader[1].board_id, board)
            test.eq(reader[1].access.write, false)
            test.eq(member.http("POST", BOARDS .. "/" .. second .. "/get_schema", {}), 403)
            local schema = ok(member.http("POST", BOARDS .. "/" .. board .. "/get_schema", { include_extensions = true }))
            test.eq(schema.pack.id, PACK)
            test.eq(#schema.extensions, 0)
            local view_page = ok(member.http("POST", BOARDS .. "/" .. board .. "/list_views", {}))
            test.eq(#view_page.views, 4)
            local result = ok(member.http("POST", BOARDS .. "/" .. board .. "/query", {}))
            test.eq(#result.items, 0)
            local summary
            for _, field in ipairs(schema.compiled.fields) do if field.code == "title" then summary = field end end
            test.eq(assert(summary).index, "none")
            test.eq(summary.track, true)
        end)

        test.it("runs grouped Work queries and preserves the prepared sprint close contract", function()
            local owner = session("admin")
            local board = ok(owner.http("POST", BOARDS, draft("Sprints"))).board_id :: string
            ok(owner.http("POST", BOARDS .. "/" .. board .. "/apply_schema", {
                declaration = { plugins = { { use = PLANNING }, { use = "kickside.work.search:plugin" }, { use = "test.kanban:search_plugin" } },
                    scopes = { "kickside.work.search:text" } },
                plugin_configs = { [PLANNING] = { issue_types = ISSUE_TYPES } },
            }))
            local invalid_sprint = create_item(owner, board, "sprint", {
                planning_name = "Invalid dates", planning_start = "2026-11-23", planning_end = "2026-11-10",
            })
            local refused = apply(owner, board, { op = "transition", item = invalid_sprint, transition = "start" })
            test.eq(refused.findings[1].code, "planning_dates_out_of_order")
            local sprint = create_item(owner, board, "sprint", {
                planning_name = "Sprint A", planning_start = "2026-11-10", planning_end = "2026-11-23",
            })
            local next_sprint = create_item(owner, board, "sprint", { planning_name = "Sprint B" })
            test.eq(apply(owner, board, { op = "transition", item = sprint, transition = "start" }).status, "applied")
            local epic = create_item(owner, board, "epic", { title = "Delivery Epic" })
            local task = create_item(owner, board, "task", {
                title = "Kanban Alpha task", planning_sprint = { board = board, item = sprint },
            }, epic)
            local bug = create_item(owner, board, "bug", { title = "Kanban Beta bug" }, epic)
            local preview = checked(owner.call("plan_close", { sprint_id = sprint, rollover_id = next_sprint }, board))
            test.eq(#preview.snapshot.members, 1)
            test.eq(preview.snapshot.members[1].item_id, task)
            local denied = apply(owner, board, { op = "transition", item = sprint, transition = "close" })
            test.eq(denied.status, "denied")
            test.eq(denied.findings[1].code, "transition_preparer_required")
            test.eq(apply(owner, board, { op = "set", item = task, values = { story_points = 3 } }).status, "applied")
            local _, stale = owner.call("close", { snapshot = preview.snapshot, token = preview.token, key = (uuid.v4()) }, board)
            test.eq(assert(stale):details().code, "planning_snapshot_stale")
            preview = checked(owner.call("plan_close", { sprint_id = sprint, rollover_id = next_sprint }, board))
            local closed = checked(owner.call("close", {
                snapshot = preview.snapshot, token = preview.token, key = (uuid.v4()),
            }, board))
            test.eq(closed.applied, true)
            local item = ok(owner.http("POST", BOARDS .. "/" .. board .. "/get", { item = { id = task } }))
            test.eq(item.item.values.planning_sprint.item, next_sprint)
            local query_path = BOARDS .. "/" .. board .. "/query"
            local page = ok(owner.http("POST", query_path, {
                where = { field = "type", op = "in", value = { "task", "bug" } },
                group_by = "state", order = { { field = "rank" } }, limit = 1,
            }))
            test.eq(page.groups[1].value, "todo")
            test.eq(page.groups[1].count, 2)
            test.eq(#page.groups[1].items, 1)
            test.not_nil(page.groups[1].after)
            local search_request = { where = { match = "Kanban" }, limit = 1 }
            local status, reply = owner.http("POST", query_path, search_request)
            if status ~= 200 then
                test.eq(reply.details.code, "search_indexing")
                await_search(owner, board)
                status, reply = owner.http("POST", query_path, search_request)
            end
            local search = ok(status, reply)
            test.eq(await_search(owner, board), 0, "the committed Search result needs no new notice")
            test.not_nil(search.after)
            local second = ok(owner.http("POST", query_path, { where = { match = "Kanban" }, limit = 1, after = search.after }))
            local ids = { [search.items[1].id] = true, [second.items[1].id] = true }
            test.is_true(ids[task])
            test.is_true(ids[bug])

            local path = BOARDS .. "/" .. board
            local schema = ok(owner.http("POST", path .. "/get_schema", { include_extensions = true }))
            test.eq(schema.declaration.scopes[1], "kickside.work.search:text")
            -- One board panel per role: Search's own placement orders before the fixture's for board:search.
            test.eq(#schema.extensions, 2)
            test.eq(schema.extensions[1].id, "kickside.work.planning:sprints_panel")
            test.eq(schema.extensions[1].target, "board:sprints")
            test.eq(schema.extensions[2].id, "kickside.work.search:search_panel")
            test.eq(schema.extensions[2].target, "board:search")
            ok(owner.http("POST", path .. "/apply_schema", {
                expected_generation = schema.generation,
                declaration = { scopes = {}, plugins = { { use = PLANNING } } },
            }))
            local deactivated = ok(owner.http("POST", path .. "/get_schema", { include_extensions = true }))
            test.eq(#deactivated.extensions, 1)
            test.eq(deactivated.extensions[1].id, "kickside.work.planning:sprints_panel")
            local views = ok(owner.http("POST", path .. "/list_views", {})).views
            for _, view in ipairs(views) do
                if view.title == "Board" or view.title == "Backlog" then
                    local available = ok(owner.http("POST", "/api/v1/work/views/" .. view.view_id .. "/run", { limit = 1 }))
                    test.not_nil(available.items[1])
                end
            end
        end)

        test.it("uses the Time binding in a Kanban scope filter", function()
            local owner = session("admin")
            local board = ok(owner.http("POST", BOARDS, draft("Logged time"))).board_id :: string
            local path = BOARDS .. "/" .. board
            local plugin = "kickside.work.time:plugin"
            ok(owner.http("POST", path .. "/apply_schema", {
                declaration = { plugins = { { use = plugin }, { use = "test.kanban:time_plugin" } } },
                plugin_configs = { [plugin] = { item_types = { "task" } } },
            }))
            local root = create_item(owner, board, "epic", { title = "Time tracker" })
            local logged = create_item(owner, board, "task", { title = "Logged time" }, root)
            create_item(owner, board, "task", { title = "Without time" }, root)
            local deadline = time.now():utc():add(30 * time.SECOND)
            await_attachment(owner, board, plugin, deadline)
            ok(owner.http("POST", path .. "/time/worklogs", {
                item = logged, key = (uuid.v4()), minutes = 15, work_date = time.now():utc():format("2006-01-02"),
            }))
            local schema = ok(owner.http("POST", path .. "/get_schema", { include_extensions = true }))
            local target = schema.extensions[1].target :: string
            test.eq(target, "scope:kickside.work.time:logged_time")
            local page = ok(owner.http("POST", path .. "/query", {
                scopes = { { id = target:sub(#"scope:" + 1), where = { minutes = { gt = 0 } } } },
                group_by = "state", limit = 1,
            }))
            test.eq(#page.items, 1)
            test.eq(page.items[1].id, logged)
            test.eq(page.groups[1].count, 1)
        end)

        test.it("admits only readable items into counts, cursor pages and linked endpoints", function()
            local owner, reader = session("admin"), session("member")
            local board = ok(owner.http("POST", BOARDS, draft("Access controls"))).board_id :: string
            local path = BOARDS .. "/" .. board
            local schema = ok(owner.http("POST", path .. "/get_schema", {}))
            local epic
            for _, kind in ipairs(schema.declaration.item_types) do if kind.id == "epic" then epic = kind end end
            assert(epic)
            epic.fields[#epic.fields + 1] = "level"
            epic.fields[#epic.fields + 1] = "operator_note"
            ok(owner.http("POST", path .. "/apply_schema", {
                expected_generation = schema.generation,
                declaration = {
                    fields = {
                        { code = "level", form = "text", index = "key" },
                        { code = "operator_note", form = "text", access = { read = { { user = owner.id } } } },
                    },
                    item_types = { epic },
                    visibility = { field = "level", bypass = "admin", levels = {
                        { id = "private", holders = { { user = owner.id } } },
                    } },
                },
            }))
            checked(owner.call("grant", { subject_id = reader.id, mask = 1 }, board))
            local visible = create_item(owner, board, "epic", { title = "First", operator_note = "Operator context" })
            local hidden = create_item(owner, board, "epic", { title = "Private", level = "private" })
            local other = create_item(owner, board, "epic", { title = "Last" })
            local linked = apply(owner, board, { op = "link", item = visible, type = "relates", target = { board = board, item = hidden } })
            test.eq(linked.status, "applied")
            local denied = apply(owner, board, { op = "transition", item = other, transition = "block" })
            test.eq(denied.findings[1].code, "when_failed")
            local first = ok(reader.http("POST", path .. "/query", { group_by = "state", limit = 1, order = { { field = "rank" } } }))
            test.eq(first.groups[1].count, 2)
            test.eq(first.items[1].id, visible)
            test.is_nil(first.items[1].values.operator_note)
            local last = ok(reader.http("POST", path .. "/query", { limit = 1, order = { { field = "rank" } }, after = first.after }))
            test.eq(last.items[1].id, other)
            test.is_nil(last.after)
            local included = ok(reader.http("POST", path .. "/get", { item = { id = visible }, include = { "links" } }))
            test.is_nil(included.item.values.operator_note)
            test.eq(included.links[1].unavailable, true)
            test.is_nil(included.links[1].item)
        end)
    end)
end

return { run = test.run_cases(define) }
