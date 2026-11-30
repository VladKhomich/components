-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local actors = require("actors")
local funcs = require("funcs")
local security = require("security")
local uuid = require("uuid")
local time = require("time")
local process = require("process")
local channel = require("channel")
local component = require("component")
local sql = require("sql")
local json = require("json")
local hash = require("hash")
local http_client = require("http_client")
local gateway = require("gateway")
local index = require("index")
local search_db = require("search_db")
local index_repo = require("index_repo")
local types = require("types")

type Map = { [string]: unknown }
type Call = (string, Map, string?) -> (unknown, error?)
local PLUGIN = "kickside.work.search:plugin"
local PROJECTION = "kickside.work.search:items"
local TEXT = "kickside.work.search:text"
local KEY = "kickside.work.search:key"

local function session(admin: boolean): (Call, string)
    local id = (uuid.v4())
    local actor = admin and actors.admin(id) or actors.member(id)
    local group = admin and "app.security:work_admin" or "kickside.security.groups:members"
    local ready, err = funcs.call("kickside.security.binding:materialize_group_set", { groups = { group } })
    assert(ready, tostring(err))
    local scope = assert(security.named_scope(group))
    local executor = funcs.new():with_actor(actor):with_scope(scope:with(assert(security.policy("app:caller_only"))))
    return function(op: string, request: Map, board_id: string?): (unknown, error?)
        local entry = op == "admitted_resolve" and "app:admitted_resolve" or "app:work_call"
        return executor:call(entry, { op = op, board_id = board_id, request = request })
    end, id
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

local function wait_for(owner_id: string, label: string, deadline, check: () -> boolean)
    local listener = "kickside.core.jobs:lease_release_listener"
    local inbox = assert(process.listen("kickside.jobs.lease_released"))
    assert(process.registry.register(listener, nil, process.registry.CONSISTENT))
    local timer = time.after(deadline:sub(time.now()))
    local ready = check()
    while not ready do
        local selected = channel.select({ inbox:case_receive(), timer:case_receive() })
        if selected.channel == timer then break end
        local owner = selected.value.owner_locator
        if owner and owner.kind == "component" and owner.id == owner_id then ready = check() end
    end
    assert(process.registry.unregister(listener, process.registry.CONSISTENT))
    process.unlisten(inbox)
    assert(ready, "timed out waiting for " .. label)
end

local function await_search(call: Call, id: string): integer
    local deadline = time.now():utc():add(30 * time.SECOND)
    local target: integer? = nil
    wait_for(id, "Search attachment readiness", deadline, function()
        local context = checked(call("plugin_context", { plugin = PLUGIN }, id))
        target = context.as_of :: integer
        return context.lifecycle.state == "ready"
    end)
    local result = checked(call("catch_up_projection", {
        thread_id = id, kind = PROJECTION, projection_key = "kickside.work.plugin:" .. PLUGIN,
        target_seq = assert(target), deadline = deadline:format("2006-01-02T15:04:05.000000000Z"), max_ticks = 1000,
    }, id))
    test.is_true(result.done)
    return result.ticks :: integer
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

local function state(attachment: string): Map?
    local db = assert(search_db.open())
    local rows, err = db:query("SELECT state FROM kickside_work_search_state WHERE attachment_id=$1", { attachment })
    db:release()
    assert(rows, tostring(err))
    return rows[1] and json.decode(rows[1].state :: string) :: Map or nil
end

local function observe_lexical_writes(db: sql.DB | sql.Transaction, sqlite: boolean)
    assert(db:execute("CREATE TABLE app_work_search_lexical_writes (row_id BIGINT NOT NULL)", {}))
    if sqlite then
        assert(db:execute([[CREATE TRIGGER app_work_search_lexical_write AFTER INSERT ON kickside_work_search_fts_content
            BEGIN INSERT INTO app_work_search_lexical_writes VALUES (NEW.id); END]], {}))
    else
        assert(db:execute([[CREATE FUNCTION app_work_search_lexical_write() RETURNS trigger LANGUAGE plpgsql AS $$
            BEGIN INSERT INTO app_work_search_lexical_writes VALUES (NEW.row_id); RETURN NEW; END $$]], {}))
        assert(db:execute([[CREATE TRIGGER app_work_search_lexical_write AFTER UPDATE OF content, item_key ON kickside_work_search_row
            FOR EACH ROW EXECUTE FUNCTION app_work_search_lexical_write()]], {}))
    end
end

local function define()
    test.describe("Work Search as a Work consumer", function()
        test.it("installs one migration with the engine's search index", function()
            local db = assert(search_db.open())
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
            test.not_nil(assert(state(context.attachment_id :: string)).active)
            local _, err = admin("plan_schema", { declaration = { scopes = { TEXT } } }, id)
            test.not_nil(err)
            test.eq(err:details().code, "search_field_restricted")
        end)

        test.it("bootstraps existing issues and follows edit, trash and restore", function()
            local admin = session(true)
            local id = create(admin, declaration())
            local issue = apply(admin, id, { op = "create", type = "issue",
                values = { title = "Magenta", description = ("ordinary text "):rep(300) .. "silvertail" } }).item
            checked(admin("apply_schema", { declaration = { plugins = { { use = PLUGIN } }, scopes = { TEXT } } }, id))
            test.eq(indexed(admin, id, "magenta", 1)[1].id, issue)
            test.eq(indexed(admin, id, "silvertail", 1)[1].id, issue)
            test.eq(await_search(admin, id), 0, "a committed Search cursor needs no new notice")

            apply(admin, id, { op = "set", item = issue, values = { title = "Scarlet" } })
            test.eq(indexed(admin, id, "scarlet", 1)[1].id, issue)
            test.eq(#indexed(admin, id, "magenta", 0), 0)
            apply(admin, id, { op = "delete", item = issue })
            indexed(admin, id, "silvertail", 0)
            apply(admin, id, { op = "restore", item = issue })
            test.eq(indexed(admin, id, "silvertail", 1)[1].id, issue)
        end)

        test.it("advances a progress page without rewriting lexical content", function()
            local admin = session(true)
            local schema = declaration(TEXT)
            schema.processes[1].states[1].kind = "automated"
            schema.processes[1].states[1].run = { stage = "build" }
            local id = create(admin, schema)
            local first = apply(admin, id, { op = "create", type = "issue", values = { title = "Viridian" } }).item
            local second = apply(admin, id, { op = "create", type = "issue", values = { title = "Viridian" } }).item
            indexed(admin, id, "viridian", 2)

            local attachment = checked(admin("plugin_context", { plugin = PLUGIN }, id)).attachment_id :: string
            local generation = assert(state(attachment)).active.id
            local db = assert(search_db.open())
            local sqlite = db:type() == sql.type.SQLITE
            observe_lexical_writes(db, sqlite)
            local function writes(): integer
                return assert(db:query([[SELECT COUNT(*) AS n FROM app_work_search_lexical_writes w
                    JOIN kickside_work_search_row r ON r.row_id=w.row_id WHERE r.generation_id=$1]], { generation }))[1].n :: integer
            end

            local progress = checked(admin("apply", { key = "checkpoint-page", ops = {
                { op = "report", item = first, visit = 1, attempt = 1, kind = "progress", progress = { step = 1 } },
                { op = "report", item = second, visit = 1, attempt = 1, kind = "progress", progress = { step = 1 } },
            } }, id))
            test.eq(progress.outcomes[1].status, "applied")
            test.eq(progress.outcomes[2].status, "applied")
            indexed(admin, id, "viridian", 2)
            local progress_writes = writes()
            local work_db = assert(sql.get("app:db"))
            local revisions = assert(work_db:query([[SELECT item_id, updated_seq FROM kickside_work_item
                WHERE board_id=$1 AND item_id IN ($2,$3)]], { id, first, second }))
            assert(work_db:release())
            local advanced = 0
            for _, revision in ipairs(revisions) do
                local row = assert(db:query([[SELECT source_seq FROM kickside_work_search_row
                    WHERE generation_id=$1 AND item_id=$2]], { generation, revision.item_id }))[1]
                if row.source_seq == revision.updated_seq then advanced = advanced + 1 end
            end

            apply(admin, id, { op = "set", item = first, values = { title = "Cerulean" } })
            local edited = indexed(admin, id, "cerulean", 1)[1].id
            local still_matches = indexed(admin, id, "viridian", 1)[1].id
            local edit_writes = writes() - progress_writes
            if sqlite then
                assert(db:execute("DROP TRIGGER app_work_search_lexical_write", {}))
            else
                assert(db:execute("DROP TRIGGER app_work_search_lexical_write ON kickside_work_search_row", {}))
                assert(db:execute("DROP FUNCTION app_work_search_lexical_write()", {}))
            end
            assert(db:execute("DROP TABLE app_work_search_lexical_writes", {}))
            db:release()

            test.eq(advanced, 2)
            test.eq(edited, first)
            test.eq(still_matches, second)
            test.eq(edit_writes, 1)
            test.eq(progress_writes, 0)
        end)

        test.it("advances a full page of unchanged search documents without lexical writes", function()
            local db = assert(search_db.open())
            local sqlite = db:type() == sql.type.SQLITE
            local tx = assert(db:begin())
            assert(tx:execute([[WITH RECURSIVE numbers(n) AS (VALUES(1) UNION ALL SELECT n+1 FROM numbers WHERE n<201)
                INSERT INTO kickside_work_search_row (generation_id,item_id,item_key,source_seq,content)
                SELECT 'page-generation','item-' || n,'KEY-' || n,1,'topic' FROM numbers]], {}))
            observe_lexical_writes(tx, sqlite)
            local documents: { types.Document } = {}
            for i = 1, 200 do
                documents[i] = { item_id = "item-" .. i, item_key = "KEY-" .. i, source_seq = 2, content = "topic" }
            end
            local _, err = index_repo.put_page(tx, sqlite, "page-generation", documents)
            local advanced = assert(tx:query([[SELECT COUNT(*) AS n FROM kickside_work_search_row
                WHERE generation_id=$1 AND source_seq=2 AND item_id <> 'item-201']], { "page-generation" }))[1].n
            local untouched = assert(tx:query([[SELECT source_seq FROM kickside_work_search_row
                WHERE generation_id=$1 AND item_id='item-201']], { "page-generation" }))[1].source_seq
            local writes = assert(tx:query("SELECT COUNT(*) AS n FROM app_work_search_lexical_writes", {}))[1].n
            assert(tx:rollback())
            assert(db:release())
            test.is_nil(err, tostring(err))
            test.eq(advanced, 200)
            test.eq(untouched, 1)
            test.eq(writes, 0)
        end)

        test.it("rebuilds a generation after a state-feed gap", function()
            local admin = session(true)
            local id = create(admin, declaration(TEXT))
            local retained = apply(admin, id, { op = "create", type = "issue", values = { title = "Glacier" } }).item
            indexed(admin, id, "glacier", 1)
            local attachment = checked(admin("plugin_context", { plugin = PLUGIN }, id)).attachment_id :: string
            local original = assert(state(attachment)).active.id
            local db = assert(sql.get("app:db"))
            assert(db:execute("UPDATE kickside_work_board SET tombstone_floor_seq=applied_seq + 1 WHERE board_id=$1", { id }))
            db:release()
            for _ = 1, 3 do
                apply(admin, id, { op = "create", type = "issue", values = { title = "Granite" } })
            end
            await_search(admin, id)
            local replacement = assert(state(attachment))
            test.is_true(replacement.active.id ~= original)
            test.is_nil(replacement.retired)
            test.is_nil(replacement.building)
            test.eq(indexed(admin, id, "glacier", 1)[1].id, retained)
            indexed(admin, id, "granite", 3)
        end)

        test.it("switches generations on scope and prefix changes and retires old rows", function()
            local admin = session(true)
            local id = create(admin, declaration(TEXT))
            local issue = apply(admin, id, { op = "create", type = "issue", values = { title = "Orchid" } }).item
            local attachment = checked(admin("plugin_context", { plugin = PLUGIN }, id)).attachment_id :: string
            local original = indexed(admin, id, "orchid", 1)[1]
            local old_generation = assert(state(attachment)).active.id
            local prefix = declaration().key_prefix :: string
            checked(admin("apply_schema", { declaration = { key_prefix = prefix, scopes = { KEY } } }, id))
            local result = indexed(admin, id, prefix .. "-1", 1)
            test.eq(result[1].id, issue)
            test.eq(result[1].key, prefix .. "-1")
            indexed(admin, id, "orchid", 0)
            indexed(admin, id, original.key :: string, 0)
            local current = assert(state(attachment))
            test.is_true(current.active.id ~= old_generation)
            test.is_nil(current.retired)
            test.is_nil(current.building)

            checked(admin("apply_schema", { declaration = { scopes = {}, plugins = {} } }, id))
            wait_for(attachment, "Search attachment deletion", time.now():add(30 * time.SECOND), function()
                return #assert(component.list_system({ component_ids = { attachment }, limit = 1 })) == 0
            end)
            test.is_nil(state(attachment))
            local answer, err = (admin :: Call)("query", { where = { match = prefix .. "-1" } }, id)
            test.is_nil(answer)
            test.eq(assert(err):details().code, "search_unavailable")
        end)

        test.it("checks that an indexed revision still matches the visible Work item", function()
            local admin = session(true)
            local id = create(admin, declaration(TEXT))
            local first = apply(admin, id, { op = "create", type = "issue", values = { title = "Quartz" } }).item
            local second = apply(admin, id, { op = "create", type = "issue", values = { title = "Quartz" } }).item
            indexed(admin, id, "quartz", 2)
            local attachment = checked(admin("plugin_context", { plugin = PLUGIN }, id)).attachment_id :: string
            local generation = assert(state(attachment)).active.id
            local db = assert(search_db.open())
            assert(db:execute("UPDATE kickside_work_search_row SET source_seq=0 WHERE generation_id=$1 AND item_id=$2", { generation, first }))
            db:release()

            local items = assert(find(admin, id, "quartz"))
            test.eq(#items, 1)
            test.eq(items[1].id, second)
        end)

        test.it("returns a member's Work result beside many unrelated lexical matches", function()
            local admin = session(true)
            local member, member_id = session(false)
            local id = create(admin, declaration(TEXT))
            checked(admin("grant", { subject_id = member_id, mask = 1 }, id))
            local own = apply(admin, id, { op = "create", type = "issue", values = { title = "Roadmap" } }).item
            test.eq(indexed(member, id, "roadmap", 1, admin)[1].id, own)
            local foreign = "fixture-" .. id
            local db = assert(search_db.open())
            local sqlite = db:type() == sql.type.SQLITE
            local own_rows = assert(db:query("SELECT generation_id FROM kickside_work_search_row WHERE item_id=$1", { own }))
            local foreign_content = "roadmap " .. index.lexical_scope_token(own_rows[1].generation_id) .. "@scope.invalid"
            local tx = assert(db:begin())
            local sequence = sqlite and "WITH RECURSIVE counter(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM counter WHERE n<100000) " or ""
            local source = sqlite and "counter" or "generate_series(1,100000) AS counter(n)"
            assert(tx:execute(sequence .. [[INSERT INTO kickside_work_search_row (generation_id,item_id,item_key,source_seq,content)
                SELECT $1,'foreign-'||n,'FOREIGN-'||n,1,$2 FROM ]] .. source, { foreign, foreign_content }))
            if sqlite then
                assert(tx:execute([[INSERT INTO kickside_work_search_fts (rowid,content,scope_token)
                    SELECT row_id,content,$1 FROM kickside_work_search_row WHERE generation_id=$2]],
                    { index.lexical_scope_token(foreign), foreign }))
            end
            assert(tx:commit())
            db:release()
            test.eq(indexed(member, id, "roadmap", 1, admin)[1].id, own)
        end)

        test.it("returns verified results when the candidate budget is spent", function()
            local admin = session(true)
            local id = create(admin, declaration(TEXT))
            local item = apply(admin, id, { op = "create", type = "issue", values = { title = "Commonword commonword commonword commonword" } }).item
            apply(admin, id, { op = "create", type = "issue", values = { title = "Unrelated" } })
            local found = indexed(admin, id, "commonword", 1)[1]
            indexed(admin, id, "unrelated", 1)
            local db = assert(search_db.open())
            local sqlite = db:type() == sql.type.SQLITE
            local active = assert(db:query("SELECT generation_id FROM kickside_work_search_row WHERE item_id=$1", { item }))[1].generation_id
            local tx = assert(db:begin())
            -- Seed stale lexical candidates without issuing thousands of Work commands.
            assert(tx:execute([[WITH RECURSIVE counter(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM counter WHERE n<2600)
                INSERT INTO kickside_work_search_row (generation_id,item_id,item_key,source_seq,content)
                SELECT $1,'stale-'||n,'STALE-'||n,1,'commonword many unrelated words in this document' FROM counter]], { active }))
            if sqlite then
                assert(tx:execute([[INSERT INTO kickside_work_search_fts (rowid,content,scope_token)
                    SELECT row_id,content,$1 FROM kickside_work_search_row WHERE generation_id=$2 AND item_id LIKE 'stale-%']],
                    { index.lexical_scope_token(active), active }))
                local matches = assert(tx:query([[SELECT count(*) AS n FROM kickside_work_search_fts
                    WHERE kickside_work_search_fts MATCH $1]], {
                    'scope_token : "' .. index.lexical_scope_token(active) .. '" AND content : commonword',
                }))
                test.eq(matches[1].n, 2601)
            end
            assert(tx:commit())
            db:release()

            local where = { match = "commonword" }
            local result = checked(admin("query", { where = where }, id))
            test.eq(#result.items, 1, "verified page")
            test.eq(result.items[1].id, item)
            test.eq(result.incomplete, true, "page budget")
            local count = checked(admin("count", { where = where }, id))
            test.eq(count.total, 1, "verified count")
            test.eq(count.incomplete, true, "count budget")
            local inverse = checked(admin("query", { where = { ["not"] = where } }, id))
            test.eq(#inverse.items, 0, "unproven inverse")
            test.eq(inverse.incomplete, true)
            test.eq(indexed(admin, id, found.key:lower(), 1)[1].id, item)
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

        test.it("finds the visible match beside 2,001 hidden matches", function()
            local owner, owner_id = session(true)
            local reader, reader_id = session(false)
            local schema = declaration(TEXT)
            schema.fields[3] = { code = "audience", form = "text", index = "key" }
            schema.item_types[1].fields[3] = "audience"
            schema.visibility = { field = "audience", levels = { { id = "private", holders = { { user = owner_id } } } } }
            local id = create(owner, schema)
            checked(owner("grant", { subject_id = reader_id, mask = 1 }, id))
            local public = apply(owner, id, { op = "create", type = "issue", values = { title = "Tourmaline" } }).item
            local hidden = apply(owner, id, { op = "create", type = "issue", values = { title = "Tourmaline Tourmaline Tourmaline", audience = "private" } }).item
            indexed(owner, id, "tourmaline", 2)

            local db = assert(search_db.open())
            local sqlite = db:type() == sql.type.SQLITE
            local tx = assert(db:begin())
            local generation = assert(tx:query("SELECT generation_id FROM kickside_work_search_row WHERE item_id=$1", { hidden }))[1].generation_id
            local counter = "WITH RECURSIVE counter(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM counter WHERE n<2000) "
            local work_db = assert(sql.get("app:db"))
            local work_tx = assert(work_db:begin())
            assert(work_tx:execute(counter .. [[INSERT INTO kickside_work_item
                (board_id,item_id,number,type,state,category,process_generation,visit,path,version,life,document,created_seq,updated_seq,created_at,updated_at)
                SELECT board_id,'hidden-'||n,number+10000+n,type,state,category,process_generation,visit,path,version,life,document,created_seq,updated_seq,created_at,updated_at
                FROM kickside_work_item, counter WHERE board_id=$1 AND item_id=$2]], { id, hidden }))
            local generated = "work_" .. tostring(hash.sha256(id)):gsub("[^a-fA-F0-9]", ""):lower():sub(1, 16) .. "_item"
            assert(work_tx:execute(counter .. "INSERT INTO " .. generated .. [[
                (item_id,type,state,category,path,rank,number,life,version,created_seq,updated_seq,created_at,updated_at,f3_key,f3_state)
                SELECT 'hidden-'||n,type,state,category,path,rank,number+10000+n,life,version,created_seq,updated_seq,created_at,updated_at,f3_key,f3_state
                FROM ]] .. generated .. ", counter WHERE item_id=$1", { hidden }))
            assert(work_tx:commit())
            assert(work_db:release())
            assert(tx:execute(counter .. [[INSERT INTO kickside_work_search_row (generation_id,item_id,item_key,source_seq,content)
                SELECT generation_id,'hidden-'||n,'HIDDEN-'||n,source_seq,content
                FROM kickside_work_search_row, counter WHERE generation_id=$1 AND item_id=$2]], { generation, hidden }))
            if sqlite then
                assert(tx:execute([[INSERT INTO kickside_work_search_fts (rowid,content,scope_token)
                    SELECT row_id,content,$1 FROM kickside_work_search_row WHERE generation_id=$2 AND item_id LIKE 'hidden-%']],
                    { index.lexical_scope_token(generation), generation }))
            end
            assert(tx:commit())
            db:release()

            local answer = checked(reader("query", { where = { match = "tourmaline" } }, id))
            test.eq(#answer.items, 1)
            test.eq(answer.items[1].id, public)
            local owner_page = checked(owner("query", { where = { match = "tourmaline" } }, id))
            test.eq(owner_page.incomplete, true)
        end)

        test.it("rejects a board write between lexical lookup and id verification", function()
            local admin, admin_id = session(true)
            local id = create(admin, declaration(TEXT))
            local item = apply(admin, id, { op = "create", type = "issue", values = { title = "Beryl" } }).item
            indexed(admin, id, "beryl", 1)
            local scope = assert(security.named_scope("app.security:work_admin"))
            local caller = funcs.new():with_actor(actors.admin(admin_id))
                :with_scope(scope:with(assert(security.policy("app:caller_only"))))
                :with_context({ search_interleave_item = item })
            local page, err = caller:call("app:work_call",
                { op = "query", board_id = id, request = { where = { match = "beryl" } } })
            test.is_nil(page)
            test.eq(assert(err):details().code, "search_snapshot_changed")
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
            test.is_true(err:kind() == errors.PERMISSION_DENIED or err:kind() == errors.NOT_FOUND)
        end)
    end)
end
return { run = test.run_cases(define) }
