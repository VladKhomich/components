-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local actors = require("actors")
local funcs = require("funcs")
local security = require("security")
local uuid = require("uuid")
local time = require("time")
local channel = require("channel")
local jobs = require("jobs")
local gateway = require("gateway")
local http_client = require("http_client")
local sql = require("sql")
local json = require("json")

type Map = { [string]: unknown }
type Call = (string, Map, string?) -> (unknown, error?)
local PLUGIN = "kickside.work.search:plugin"
local PROJECTION = "kickside.work.search:items"
local TEXT = "kickside.work.search:text"
local KEY = "kickside.work.search:key"

local function session(admin: boolean): (Call, string, security.Actor, security.Scope)
    local actor, scope = actors.user(admin)
    local executor = funcs.new():with_actor(actor):with_scope(scope:with(assert(security.policy("app:caller_only"))))
    return function(op: string, request: Map, board_id: string?): (unknown, error?)
        local entry = op == "admitted_resolve" and "app:admitted_resolve" or "app:work_call"
        return executor:call(entry, { op = op, board_id = board_id, request = request })
    end, actor:id(), actor, scope
end

local function declaration(scope: string?): Map
    local prefix = "SE" .. (uuid.v4()):sub(1, 6):upper()
    return {
        key_prefix = prefix,
        fields = {
            { code = "title", form = "text", index = "none" },
            { code = "description", form = "text", index = "none" },
        },
        item_types = { { id = "issue", process = "issue", fields = { "title", "description" } } },
        processes = { { id = "issue", initial = "open", states = { { id = "open", category = "started" } } } },
        scopes = scope and { scope } or {},
        plugins = scope and { { use = PLUGIN } } or {},
    }
end

local function checked(value: unknown, err: error?): Map
    assert(value, err and (tostring(err) .. " " .. json.encode(err:details() or {})) or "missing response")
    return value :: Map
end

local function create(call: Call, schema: Map): string
    return checked(call("create", { title = "Work Search", declaration = schema, idempotency_key = (uuid.v4()) })).board_id :: string
end

local function apply(call: Call, id: string, op: Map): Map
    local result = checked(call("apply", { ops = { op } }, id))
    local outcome = result.outcomes[1] :: Map
    assert(outcome.status == "applied", json.encode(outcome))
    return outcome
end

local function await_job(id: string)
    local deadline = time.after("30s")
    local ticker = time.ticker("100ms")
    local ticks = ticker:channel()
    local job, err
    repeat
        job, err = jobs.get_job(id)
        if err or not job then break end
        if job.status == "done" or job.status == "dead" or job.status == "cancelled"
            or (job.slot and job.status == "pending" and job.scheduled_at == nil) then
            ticker:stop()
            assert(not job.last_error, tostring(job.last_error))
            return
        end
    until channel.select({ ticks:case_receive(), deadline:case_receive() }).channel == deadline
    ticker:stop()
    error("job " .. id .. " did not settle: " .. (err and tostring(err) or json.encode(job)), 0)
end

local function await_attachment(id: string)
    local slots = assert(jobs.list_owner_jobs({ kind = "component", id = id }, nil, 1))
    await_job(assert(slots[1], "missing board attachment lifecycle job").id)
end

local function await_search(call: Call, id: string): Map
    local context = checked(call("plugin_context", { plugin = PLUGIN }, id))
    if context.lifecycle.state == "pending" then
        await_attachment(id)
        context = checked(call("plugin_context", { plugin = PLUGIN }, id))
    end
    test.eq(context.lifecycle.state, "ready", json.encode(context.lifecycle))
    local caught, err = call("catch_up_projection", {
        thread_id = id, kind = PROJECTION, target_seq = context.as_of,
        deadline = time.now():utc():add(30 * time.SECOND):format(time.RFC3339NANO), max_ticks = 1000,
    }, id)
    if err then
        local current = checked(call("plugin_context", { plugin = PLUGIN }, id))
        error(tostring(err) .. ": " .. json.encode(current.projections[PROJECTION]), 0)
    end
    local result = checked(caught)
    test.is_true(result.done)
    return result
end

local function create_items(call: Call, id: string, count: integer, values: Map): { string }
    local ids: { string } = {}
    for first = 1, count, 200 do
        local ops: { Map } = {}
        for i = first, math.min(count, first + 199) do
            ops[#ops + 1] = { op = "create", type = "issue", values = values }
        end
        local outcomes = checked(call("apply", { ops = ops }, id)).outcomes
        test.eq(#outcomes, #ops)
        for _, outcome in ipairs(outcomes) do
            test.eq(outcome.status, "applied", json.encode(outcome))
            ids[#ids + 1] = outcome.item :: string
        end
    end
    return ids
end

local function find(call: Call, id: string, text: string): { Map }?
    local answer, err = call("query", { where = { match = text } }, id)
    if err and (err:details() or {}).code == "search_indexing" then return nil end
    return checked(answer, err).items :: { Map }
end

local function indexed(call: Call, id: string, text: string, count: integer, owner: Call?): { Map }
    await_search(owner or call, id)
    local items = assert(find(call, id, text), "Search cursor did not publish " .. text)
    test.eq(#items, count, "search for " .. text)
    return items
end

local function define()
    test.describe("Work Search as a Work consumer", function()
        test.it("gives Search callers only the installed public surface", function()
            local member = session(false)
            local access = checked(member("caller_access", {}))
            test.is_false(access.index_db)
            test.is_false(access.arbitrary_method)
        end)

        test.it("installs one migration with the engine's search index", function()
            local db = assert(sql.get("app:search_db"))
            local sqlite = db:type() == sql.type.SQLITE
            local migrations = assert(db:query("SELECT id FROM _migrations WHERE id LIKE $1", {
                "kickside.work%search%:%",
            }))
            local indexes
            if sqlite then
                indexes = assert(db:query([[SELECT sql AS definition FROM sqlite_schema
                    WHERE type = 'table' AND name = 'kickside_work_search_fts']]))
            else
                indexes = assert(db:query([[SELECT indexdef AS definition FROM pg_indexes
                    WHERE schemaname = current_schema() AND tablename = 'kickside_work_search_row'
                    AND indexname = 'kickside_work_search_fts']]))
            end
            assert(db:release())
            test.eq(#indexes, 1)
            local method = sqlite and "using fts5" or "using gist"
            test.is_true((indexes[1].definition :: string):lower():find(method, 1, true) ~= nil)
            test.eq(#migrations, 1)
            test.eq(migrations[1].id, "kickside.work.search.migrations:01_search")
        end)

        test.it("discovers the admitted title and description resolver", function()
            local admin = session(true)
            local id = create(admin, declaration(TEXT))
            local schema = checked(admin("get_schema", {}, id))
            test.eq(#schema.declaration.scopes, 1)
            test.eq(schema.declaration.scopes[1], TEXT)
            test.not_nil(checked(admin("plugin_context", { plugin = PLUGIN }, id)).attachment_id)
        end)

        test.it("offers the Search board panel and serves its bundle", function()
            local admin = session(true)
            local id = create(admin, declaration(TEXT))
            local schema = checked(admin("get_schema", { include_extensions = true }, id))
            local panel: Map? = nil
            for _, entry in ipairs(schema.extensions or {}) do
                if entry.id == "kickside.work.search:search_panel" then panel = entry end
            end
            assert(panel, "Search board panel placement")
            test.eq(panel.slot, "board_panel")
            test.eq(panel.target, "board:search")
            test.eq(panel.tag, "kickside-work-search-panel")
            test.eq(panel.access, "read")
            test.eq(panel.plugin, PLUGIN)
            local bundle, err = http_client.get(gateway.url("/kickside-work-search/search.js"))
            assert(bundle and not err, tostring(err))
            test.eq(bundle.status_code, 200)
            test.is_true(bundle.body:find('from "@wippy-fe/proxy"', 1, true) ~= nil, "the bundle defines its element")
        end)

        test.it("refuses to open a resolver outside the Work plugins group", function()
            local admin = session(true)
            local answer, err = admin("open_resolver", {})
            test.is_nil(answer)
            test.eq(assert(err):kind(), errors.PERMISSION_DENIED)
        end)

        test.it("marks a restricted resolver page incomplete only when another visible hit exists", function()
            local owner, owner_id = session(true)
            local reader, reader_id = session(false)
            local schema = declaration(TEXT)
            schema.fields[3] = { code = "audience", form = "text", index = "key" }
            schema.item_types[1].fields[3] = "audience"
            schema.visibility = { field = "audience", levels = { { id = "private", holders = { { user = owner_id } } } } }
            local id = create(owner, schema)
            checked(owner("grant", { subject_id = reader_id, mask = 1 }, id))
            local visible = apply(owner, id, { op = "create", type = "issue", values = { title = "Cobalt cobalt cobalt" } }).item
            local hidden = apply(owner, id, { op = "create", type = "issue",
                values = { title = "Cobalt among several other words", audience = "private" } }).item
            indexed(owner, id, "cobalt", 2)
            local context = checked(owner("plugin_context", { plugin = PLUGIN }, id))
            local request = { binding = TEXT, query = "cobalt", limit = 1, restricted = true,
                stamp = { as_of = context.as_of, generation = context.generation } }
            local owner_page = checked(owner("admitted_resolve", request, id))
            test.eq(owner_page.ids[1], visible)
            test.eq(owner_page.incomplete, true)
            local reader_page = checked(reader("admitted_resolve", request, id))
            test.eq(#reader_page.ids, 1)
            test.eq(reader_page.ids[1], visible)
            test.is_nil(reader_page.incomplete)

            local owner_rest = checked(owner("admitted_resolve", { binding = TEXT, query = "among", limit = 1,
                restricted = true, stamp = request.stamp }, id))
            test.eq(owner_rest.ids[1], hidden)
        end)

        test.it("lets boards with private text adopt key search", function()
            local admin = session(true)
            local schema = declaration(KEY)
            schema.fields[2].access = { read = { { group = "app.security:work_admin" } } }
            local id = create(admin, schema)
            local context = checked(admin("plugin_context", { plugin = PLUGIN }, id))
            test.not_nil(context.attachment_id)
            local current = checked(admin("get_schema", {}, id))
            test.eq(current.declaration.scopes[1], KEY)
            await_search(admin, id)
            for _, scopes in ipairs({ { TEXT }, { KEY, TEXT } }) do
                local _, err = admin("plan_schema", { declaration = { scopes = scopes } }, id)
                test.eq(assert(err):details().code, "search_field_restricted")
            end
        end)

        test.it("searches by key and text when both resolvers are adopted", function()
            local admin = session(true)
            local id = create(admin, declaration(KEY))
            local issue = apply(admin, id, { op = "create", type = "issue", values = {
                title = "Cinnabar", description = "Vermilion",
            } }).item
            local item = checked(admin("get", { item = { id = issue } }, id)).item
            local request = { declaration = { scopes = { KEY, TEXT } } }
            checked(admin("plan_schema", request, id))
            checked(admin("apply_schema", request, id))
            local schema = checked(admin("get_schema", {}, id))
            test.eq(#schema.declaration.scopes, 2)

            await_search(admin, id)
            for _, query in ipairs({ (item.key :: string):lower(), "cinnabar", "vermilion" }) do
                local matches = assert(find(admin, id, query))
                test.eq(#matches, 1, query)
                test.eq(matches[1].id, issue)
            end
        end)

        test.it("bootstraps existing issues and follows edit, trash and restore", function()
            local admin = session(true)
            local id = create(admin, declaration())
            local issue = apply(admin, id, { op = "create", type = "issue",
                values = { title = "Magenta", description = ("ordinary text "):rep(300) .. "silvertail" } }).item
            checked(admin("apply_schema", { declaration = { plugins = { { use = PLUGIN } }, scopes = { TEXT } } }, id))
            test.eq(indexed(admin, id, "magenta", 1)[1].id, issue)
            test.eq(indexed(admin, id, "silvertail", 1)[1].id, issue)
            test.eq(await_search(admin, id).ticks, 0, "a committed Search cursor needs no new notice")

            apply(admin, id, { op = "set", item = issue, values = { title = "Scarlet" } })
            test.eq(indexed(admin, id, "scarlet", 1)[1].id, issue)
            test.eq(#indexed(admin, id, "magenta", 0), 0)
            apply(admin, id, { op = "delete", item = issue })
            indexed(admin, id, "silvertail", 0)
            apply(admin, id, { op = "restore", item = issue })
            test.eq(indexed(admin, id, "silvertail", 1)[1].id, issue)
        end)

        test.it("keeps unchanged lexical matches when a progress page advances their revisions", function()
            local admin = session(true)
            local schema = declaration(TEXT)
            schema.processes[1].states[1].kind = "automated"
            schema.processes[1].states[1].run = { stage = "build" }
            local id = create(admin, schema)
            local first = apply(admin, id, { op = "create", type = "issue", values = { title = "Viridian" } }).item
            local second = apply(admin, id, { op = "create", type = "issue", values = { title = "Viridian" } }).item
            local before = indexed(admin, id, "viridian", 2)

            local progress = checked(admin("apply", { key = "checkpoint-page", ops = {
                { op = "report", item = first, visit = 1, attempt = 1, kind = "progress", progress = { step = 1 } },
                { op = "report", item = second, visit = 1, attempt = 1, kind = "progress", progress = { step = 1 } },
            } }, id))
            test.eq(progress.outcomes[1].status, "applied", json.encode(progress.outcomes[1]))
            test.eq(progress.outcomes[2].status, "applied", json.encode(progress.outcomes[2]))
            local after = indexed(admin, id, "viridian", 2)
            for i, item in ipairs(after) do
                test.eq(item.id, before[i].id)
                test.is_true(item.updated_seq > before[i].updated_seq)
            end

            apply(admin, id, { op = "set", item = first, values = { title = "Cerulean" } })
            test.eq(indexed(admin, id, "cerulean", 1)[1].id, first)
            test.eq(indexed(admin, id, "viridian", 1)[1].id, second)
        end)

        test.it("verifies every hit after a full page of non-lexical edits", function()
            local admin = session(true)
            local schema = declaration(TEXT)
            schema.fields[3] = { code = "points", form = "int", index = "none" }
            schema.item_types[1].fields[3] = "points"
            local id = create(admin, schema)
            local ids = create_items(admin, id, 201, { title = "Lazuli", points = 1 })
            await_search(admin, id)
            local untouched = { item = { id = ids[201] } }
            local prior = checked(admin("get", untouched, id)).item.updated_seq

            local edits: { Map } = {}
            for i = 1, 200 do edits[i] = { op = "set", item = ids[i], values = { points = 2 } } end
            local outcomes = checked(admin("apply", { ops = edits }, id)).outcomes
            test.eq(#outcomes, #edits)
            for _, outcome in ipairs(outcomes) do test.eq(outcome.status, "applied", json.encode(outcome)) end
            await_search(admin, id)

            local context = checked(admin("plugin_context", { plugin = PLUGIN }, id))
            local matches = checked(admin("admitted_resolve", { binding = TEXT, query = "lazuli", limit = 201,
                stamp = { as_of = context.as_of, generation = context.generation } }, id))
            test.eq(#matches.ids, 201)
            test.is_nil(matches.incomplete)
            local found: { [string]: boolean } = {}
            for _, item in ipairs(matches.ids) do found[item] = true end
            for _, item in ipairs(ids) do test.is_true(found[item]) end
            test.eq(checked(admin("get", untouched, id)).item.updated_seq, prior)
        end)

        test.it("switches generations on scope and prefix changes and removes detached search", function()
            local admin = session(true)
            local id = create(admin, declaration(TEXT))
            local issue = apply(admin, id, { op = "create", type = "issue", values = { title = "Orchid" } }).item
            local attachment = checked(admin("plugin_context", { plugin = PLUGIN }, id)).attachment_id :: string
            local original = indexed(admin, id, "orchid", 1)[1]
            local cursor = checked(admin("list_changes", {}, id)).next
            local prefix = declaration().key_prefix :: string
            checked(admin("apply_schema", { declaration = { key_prefix = prefix, scopes = { KEY } } }, id))
            local result = indexed(admin, id, prefix .. "-1", 1)
            test.not_nil(checked(admin("list_changes", { cursor = cursor }, id)).gap)
            test.eq(result[1].id, issue)
            test.eq(result[1].key, prefix .. "-1")
            indexed(admin, id, "orchid", 0)
            indexed(admin, id, original.key :: string, 0)

            checked(admin("apply_schema", { declaration = { scopes = {}, plugins = {} } }, id))
            await_attachment(id)
            local rows, component_err = (admin :: Call)("components", {}, attachment)
            local components = assert(rows, tostring(component_err)) :: { Map }
            if components[1] then
                test.not_nil(components[1].deleting_at, "Search hands off the retired attachment for deletion")
            end
            local detached, detach_err = (admin :: Call)("plugin_context", { plugin = PLUGIN }, id)
            test.is_nil(detached)
            test.eq(assert(detach_err):details().code, "plugin_inactive")
            local answer, err = (admin :: Call)("query", { where = { match = prefix .. "-1" } }, id)
            test.is_nil(answer)
            test.eq(assert(err):details().code, "search_unavailable")
        end)

        test.it("omits an indexed revision that no longer matches the visible Work item", function()
            local admin = session(true)
            local id = create(admin, declaration(TEXT))
            local first = apply(admin, id, { op = "create", type = "issue", values = { title = "Quartz" } }).item
            local second = apply(admin, id, { op = "create", type = "issue", values = { title = "Quartz" } }).item
            indexed(admin, id, "quartz", 2)
            local cursor = { thread_id = id, cursor_id = await_search(admin, id).cursor_id }
            checked(admin("pause_projection", cursor))
            apply(admin, id, { op = "set", item = first, values = { title = "Agate" } })
            local items = assert(find(admin, id, "quartz"))
            checked(admin("resume_projection", cursor))

            test.eq(#items, 1)
            test.eq(items[1].id, second)
            test.eq(indexed(admin, id, "agate", 1)[1].id, first)
        end)

        test.it("returns only verified matches when hidden items spend the candidate budget", function()
            local owner, owner_id = session(true)
            local reader, reader_id = session(false)
            local schema = declaration(TEXT)
            schema.fields[3] = { code = "audience", form = "text", index = "key" }
            schema.item_types[1].fields[3] = "audience"
            schema.visibility = { field = "audience", levels = { { id = "private", holders = { { user = owner_id } } } } }
            local id = create(owner, schema)
            checked(owner("grant", { subject_id = reader_id, mask = 1 }, id))
            local item = apply(owner, id, { op = "create", type = "issue",
                values = { title = "Commonword commonword commonword commonword" } }).item
            apply(owner, id, { op = "create", type = "issue", values = { title = "Unrelated" } })
            create_items(owner, id, 2500, { title = "Commonword among many unrelated words", audience = "private" })
            await_search(owner, id)

            local where = { match = "commonword" }
            local result = checked(reader("query", { where = where }, id))
            test.eq(#result.items, 1, "verified page")
            test.eq(result.items[1].id, item)
            test.eq(result.incomplete, true, "page budget")
            local count = checked(reader("count", { where = where }, id))
            test.eq(count.total, 1, "verified count")
            test.eq(count.incomplete, true, "count budget")
            local inverse = checked(reader("query", { where = { ["not"] = where } }, id))
            test.eq(#inverse.items, 0, "unproven inverse")
            test.eq(inverse.incomplete, true)

            local other = create(owner, declaration(TEXT))
            checked(owner("grant", { subject_id = reader_id, mask = 1 }, other))
            local separate = apply(owner, other, { op = "create", type = "issue",
                values = { title = "Commonword in a separate board with so many more words" } }).item
            test.eq(indexed(reader, other, "commonword", 1, owner)[1].id, separate)
        end)

        test.it("indexes restricted edits for their holder and hides them from the board owner", function()
            local owner = session(true)
            local holder, holder_id = session(false)
            local schema = declaration(TEXT)
            schema.fields[3] = { code = "audience", form = "text", index = "key" }
            schema.item_types[1].fields[3] = "audience"
            schema.visibility = { field = "audience", levels = { { id = "private", holders = { { user = holder_id } } } } }
            local id = create(owner, schema)
            checked(owner("grant", { subject_id = holder_id, mask = 7 }, id))
            local item = apply(holder, id, { op = "create", type = "issue", values = { title = "Peridot", audience = "private" } }).item
            test.eq(indexed(holder, id, "peridot", 1, owner)[1].id, item)
            apply(holder, id, { op = "set", item = item, values = { title = "Sphalerite" } })
            test.eq(indexed(holder, id, "sphalerite", 1, owner)[1].id, item)
            test.eq(#indexed(holder, id, "peridot", 0, owner), 0)
            test.eq(#indexed(owner, id, "sphalerite", 0), 0)
            local grouped = checked(owner("query", { where = { match = "sphalerite" }, group_by = "type" }, id))
            test.eq(#grouped.groups, 0)
            apply(holder, id, { op = "delete", item = item })
            test.eq(#indexed(holder, id, "sphalerite", 0, owner), 0)
        end)

        test.it("continues through hidden candidates to the visible match", function()
            local owner, owner_id = session(true)
            local reader, reader_id = session(false)
            local schema = declaration(TEXT)
            schema.fields[3] = { code = "audience", form = "text", index = "key" }
            schema.item_types[1].fields[3] = "audience"
            schema.visibility = { field = "audience", levels = { { id = "private", holders = { { user = owner_id } } } } }
            local id = create(owner, schema)
            checked(owner("grant", { subject_id = reader_id, mask = 1 }, id))
            create_items(owner, id, 201, { title = "Tourmaline tourmaline tourmaline", audience = "private" })
            local public = apply(owner, id, { op = "create", type = "issue",
                values = { title = "Tourmaline alongside other minerals" } }).item
            test.eq(indexed(reader, id, "tourmaline", 1, owner)[1].id, public)
        end)

        test.it("refuses candidate verification against a stale board stamp", function()
            local admin = session(true)
            local id = create(admin, declaration(TEXT))
            local item = apply(admin, id, { op = "create", type = "issue", values = { title = "Beryl" } }).item
            indexed(admin, id, "beryl", 1)
            local context = checked(admin("plugin_context", { plugin = PLUGIN }, id))
            local request = { binding = TEXT, query = "beryl", stamp = {
                as_of = context.as_of, generation = context.generation,
            } }
            test.eq(checked(admin("admitted_resolve", request, id)).ids[1], item)
            apply(admin, id, { op = "create", type = "issue", values = { title = "An unrelated edit" } })
            local page, err = (admin :: Call)("admitted_resolve", request, id)
            test.is_nil(page)
            test.eq(assert(err):details().code, "search_snapshot_changed")
        end)

        test.it("paginates lexical matches through the public HTTP query", function()
            local admin, _, actor, scope = session(true)
            local id = create(admin, declaration(TEXT))
            local first = apply(admin, id, { op = "create", type = "issue", values = { title = "Kanban Alpha" } }).item
            local second = apply(admin, id, { op = "create", type = "issue", values = { title = "Kanban Beta" } }).item
            await_search(admin, id)

            local tokens = assert(security.token_store("kickside.users.security:tokens"))
            local token = assert(tokens:create(actor, scope, { expiration = "10m" }))
            tokens:close()
            local url = gateway.url("/api/v1/work/boards/" .. id .. "/query")
            local function page(after: string?): Map
                local response = assert(http_client.request("POST", url, {
                    body = json.encode({ where = { match = "Kanban" }, order = { field = "key", dir = "asc" },
                        limit = 1, after = after }),
                    headers = { Authorization = "Bearer " .. token, ["Content-Type"] = "application/json" },
                }))
                test.eq(response.status_code, 200, response.body)
                return assert(json.decode(response.body)).data :: Map
            end
            local one = page(nil)
            test.eq(one.items[1].id, first)
            test.not_nil(one.after)
            local two = page(one.after :: string)
            test.eq(two.items[1].id, second)
            test.is_nil(two.after)
        end)

        test.it("checks live board access and visibility and preserves Work ordering across pages", function()
            local admin, admin_id = session(true)
            local member, member_id = session(false)
            local schema = declaration(TEXT)
            schema.fields[3] = { code = "audience", form = "text", index = "key" }
            schema.fields[4] = { code = "points", form = "int", index = "key" }
            schema.item_types[1].fields[3], schema.item_types[1].fields[4] = "audience", "points"
            schema.visibility = { field = "audience", bypass = "admin", levels = {
                { id = "team", holders = { { user = admin_id } } },
            } }
            local id = create(admin, schema)
            checked(admin("grant", { subject_id = member_id, mask = 1 }, id))

            local first = apply(admin, id, { op = "create", type = "issue", values = { title = "Citrine", points = 3 } }).item
            apply(admin, id, { op = "create", type = "issue", values = { title = "Citrine", audience = "team", points = 3 } })
            local last = apply(admin, id, { op = "create", type = "issue", values = { description = "Citrine", points = 7 } }).item
            apply(admin, id, { op = "create", type = "issue", values = { title = "Unrelated", points = 3 } })
            indexed(admin, id, "citrine", 3)
            local request = { where = { ["and"] = { { match = "citrine" }, { field = "type", op = "eq", value = "issue" } } },
                order = { field = "key", dir = "asc" }, limit = 1 }
            local one = checked(member("query", request, id))
            test.eq(one.items[1].id, first)
            test.not_nil(one.after)
            request.after = one.after
            local two = checked(member("query", request, id))
            test.eq(two.items[1].id, last)
            test.is_nil(two.after)

            local grouped = { where = { match = "citrine" }, group_by = "points", group_limit = 1,
                measures = { { id = "total", op = "sum", field = "points" } } }
            local group_one = checked(member("query", grouped, id))
            test.eq(group_one.groups[1].value, 3)
            test.eq(group_one.groups[1].count, 1)
            test.eq(group_one.groups[1].measures.total, "3")
            test.not_nil(group_one.group_after)
            grouped.group_after = group_one.group_after
            local group_two = checked(member("query", grouped, id))
            test.eq(group_two.groups[1].value, 7)
            test.eq(group_two.groups[1].count, 1)
            test.eq(group_two.groups[1].measures.total, "7")
            test.is_nil(group_two.group_after)

            checked(admin("revoke", { subject_id = member_id }, id))
            local denied, err = member("query", { where = { match = "citrine" } }, id)
            test.is_nil(denied)
            test.not_nil(err)
            test.eq(err:kind(), errors.PERMISSION_DENIED)
        end)
    end)
end
return { run = test.run_cases(define) }
