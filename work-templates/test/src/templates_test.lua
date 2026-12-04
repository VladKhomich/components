-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")
local uuid = require("uuid")
local sql = require("sql")
local hash = require("hash")
local registry = require("registry")
local http_client = require("http_client")
local gateway = require("gateway")
local catalog = require("catalog")
local requests = require("requests")
local time = require("time")
local json = require("json")

local PLUGIN = "kickside.work.templates:plugin"
local ACTION = "kickside.work.templates:action"
type Map = { [string]: unknown }

local invoke, activate = steps.invoke, steps.activate
local publish, instantiate, deliver = steps.publish, steps.instantiate, steps.deliver

local function catalog_events(h: fixture.Handle, attachment: string): { Map }
    return steps.call(h, "contract_request", { contract = "kickside.core:threads", method = "list_events",
        value = { thread_id = attachment, from_seq = 1, limit = 10, ascending = true } }).events :: { Map }
end

local function code(err: error?, expected: string)
    test.not_nil(err)
    test.eq((err :: error):details().code, expected)
end

local function automation(h: fixture.Handle, input: Map): Map
    local result, err = h.call("automation_fixture", input)
    assert(result, steps.detail(err))
    return result :: Map
end

return { run = test.run_cases(function()
    test.describe("Work Templates HTTP", function()

        test.it("runs against the installed Work request deadlines", function()
            local command = assert(registry.get("kickside.work.settings:command_deadline_ms"))
            local read = assert(registry.get("kickside.work.settings:read_deadline_ms"))
            test.eq(command.data.default, 5000)
            test.eq(read.data.default, 2000)
        end)

        test.it("requires authentication and module access for template endpoints", function()
            local outsider = scoped.outsider()
            local board = "00000000-0000-0000-0000-000000000000"
            local templates = "/api/work/boards/" .. board .. "/templates"
            local cases = {
                { "GET", templates },
                { "POST", templates .. "/instantiate" },
            }
            for _, c in ipairs(cases) do
                local res, err = http_client.request(c[1], gateway.url(c[2]), {
                    body = "{}", headers = { ["Content-Type"] = "application/json" },
                })
                test.is_nil(err, c[2])
                test.eq(res.status_code, 401, c[2])
                test.eq(outsider.http(c[1], c[2]).status, 403, c[2])
            end
        end)
        test.it("publishes the member access policy for exactly the two Templates endpoints", function()
            local entry = assert(registry.get("kickside.work.templates.security:member_endpoints"))
            local resources = entry.data.policy.resources
            test.eq(#resources, 2)
            test.eq(resources[1], "kickside.work.templates.api:list.endpoint")
            test.eq(resources[2], "kickside.work.templates.api:instantiate.endpoint")
        end)

        test.it("lists active versions for a reader and instantiates the selected version for a writer", function()
            local owner, member = scoped.admin(), scoped.member()
            local board = scoped.board(owner)
            activate(board)
            local first = publish(board, "First preset")
            local second = publish(board, "Second preset")
            local path = member.route(board.id, "templates")

            test.eq(member.http("GET", path).status, 403)
            assert(board.call("grant", { subject_id = member.id, mask = 1 }))
            local list = member.http("GET", path)
            test.eq(list.status, 200, list.raw)
            test.is_true(list.body.success)
            local versions = {}
            for _, template in ipairs(list.body.data.templates) do versions[template.version] = template.title end
            test.eq(#list.body.data.templates, 2)
            test.eq(versions[first.version], "First preset")
            test.eq(versions[second.version], "Second preset")

            local request = { template_id = "weekly", version = first.version, key = "http-create" }
            local denied = member.http("POST", path .. "/instantiate", request)
            test.eq(denied.status, 403, denied.raw)
            test.eq(denied.body.kind, errors.PERMISSION_DENIED)
            assert(board.call("grant", { subject_id = member.id, mask = 3 }))
            local result = member.http("POST", path .. "/instantiate", request)
            test.eq(result.status, 200, result.raw)
            test.is_true(result.body.success)
            local created = result.body.data.outcomes[1]
            test.eq(created.status, "applied")
            test.eq(assert(steps.get(board, created.item)).item.values.title, "First preset")
            local replay = member.http("POST", path .. "/instantiate", request)
            test.eq(replay.status, 200, replay.raw)
            test.is_true(replay.body.data.replayed)
            test.eq(replay.body.data.outcomes[1].item, created.item)
        end)

        test.it("returns typed failures for an inactive catalog and an unknown version", function()
            local owner = scoped.admin()
            local board = scoped.board(owner)
            local path = owner.route(board.id, "templates")
            local inactive = owner.http("GET", path)
            test.eq(inactive.status, 404, inactive.raw)
            test.eq(inactive.body.kind, errors.NOT_FOUND)
            test.eq(inactive.body.details.code, "plugin_inactive")

            activate(board)
            local missing = owner.http("POST", path .. "/instantiate", {
                template_id = "weekly", version = uuid.v4(), key = "http-missing",
            })
            test.eq(missing.status, 404, missing.raw)
            test.eq(missing.body.kind, errors.NOT_FOUND)
            test.eq(missing.body.details.code, "template_version_not_found")
        end)
    end)

    test.describe("Work Templates administration HTTP", function()
        local function publication(): Map
            return { template_id = "weekly", title = "Weekly review", key = "http-publish",
                preset = { op = "create", type = "task", values = { title = "Review the week" } },
                override_fields = { "title" } }
        end

        test.it("publishes once per key, lists and instantiates the version, and archives it", function()
            local admin = scoped.admin()
            local board = scoped.board(admin)
            activate(board)
            local path = admin.route(board.id, "templates")
            local input = publication()
            local first = admin.http("POST", path .. "/publish", input)
            test.eq(first.status, 200, first.raw)
            test.is_true(first.body.success)
            local version = first.body.data.version
            test.eq(first.body.data.template_id, input.template_id)
            test.not_nil(version)

            local replay = admin.http("POST", path .. "/publish", input)
            test.eq(replay.status, 200, replay.raw)
            test.eq(replay.body.data.version, version)

            local list = admin.http("GET", path)
            test.eq(list.status, 200, list.raw)
            test.eq(#list.body.data.templates, 1)
            test.eq(list.body.data.templates[1].version, version)
            test.eq(list.body.data.templates[1].preset.values.title, "Review the week")
            local pinned = { template_id = input.template_id, version = version }
            local created = admin.http("POST", path .. "/instantiate", {
                template_id = pinned.template_id, version = pinned.version, key = "http-published-create",
                overrides = { title = "Review next week" },
            })
            test.eq(created.status, 200, created.raw)
            local outcome = created.body.data.outcomes[1]
            test.eq(outcome.status, "applied")
            test.eq(assert(steps.get(board, outcome.item)).item.values.title, "Review next week")

            local archived = admin.http("POST", path .. "/archive", pinned)
            test.eq(archived.status, 200, archived.raw)
            test.eq(archived.body.data.version, version)
            test.is_true(archived.body.data.archived)
            local active = admin.http("GET", path)
            test.eq(active.status, 200, active.raw)
            test.eq(#active.body.data.templates, 0)
        end)

        test.it("requires the management capability even for a member with board ADMIN", function()
            local admin, member = scoped.admin(), scoped.member()
            local board = scoped.board(admin)
            activate(board)
            assert(board.call("grant", { subject_id = member.id, mask = 8 }))
            local path = admin.route(board.id, "templates")
            local published = admin.http("POST", path .. "/publish", publication())
            test.eq(published.status, 200, published.raw)
            test.eq(member.http("POST", path .. "/publish", publication()).status, 403)
            test.eq(member.http("POST", path .. "/archive", {
                template_id = published.body.data.template_id, version = published.body.data.version,
            }).status, 403)
        end)

        test.it("returns a typed error for an invalid preset", function()
            local admin = scoped.admin()
            local board = scoped.board(admin)
            activate(board)
            local invalid = publication()
            invalid.preset = { op = "update", type = "task" }
            local response = admin.http("POST", admin.route(board.id, "templates/publish"), invalid)
            test.eq(response.status, 400, response.raw)
            test.eq(response.body.kind, errors.INVALID)
            test.eq(response.body.details.code, "invalid_shape")
        end)
    end)

    test.describe("Work templates", function()
        test.it("creates fixture boards under the installed Work administrator role", function()
            local board = scoped.board(scoped.admin())
            local groups = board.actor:meta().security_groups
            test.eq(#groups, 2)
            test.eq(groups[1], "kickside.security.groups:members")
            test.eq(groups[2], "app.security:work_admin")
            test.not_nil((board.call("get_schema", {})))
        end)

        test.it("replays the exact submitted public apply request after attachment teardown", function()
            local h = scoped.board(scoped.admin())
            local attachment = activate(h)
            local current = steps.call(h, "plugin_context", { plugin = PLUGIN })
            local template = publish(h, "Catalog-only default")
            local ops = { { op = "create", type = "task", values = template.preset.values } }
            local request = {
                key = "x1-decision25-exact-request",
                source = "work-templates",
                origin = { template_id = "weekly", version = template.version, overrides_hash = "empty" },
                expected_generation = current.generation,
            }
            local first, write_err = steps.apply(h, ops, request)
            assert(first, steps.detail(write_err))
            test.is_true(first.applied)
            local updated = steps.call(h, "apply_schema", { declaration = { plugins = {} } })
            steps.detached(h, attachment)
            local _, inactive = invoke(h.call, "list", { board_id = h.id })
            code(inactive, "plugin_inactive")

            request.replay_only = true
            local replay, replay_err = steps.apply(h, ops, request)
            assert(replay, steps.detail(replay_err))
            test.is_true(replay.replayed)
            test.eq(replay.seq, first.seq)
            test.eq(replay.outcomes[1].item, first.outcomes[1].item)

            local changed = { { op = "create", type = "task", values = { title = "Changed" } } }
            local _, value_err = steps.apply(h, changed, request)
            code(value_err, "idempotency_conflict")
            request.expected_generation = updated.generation
            local _, generation_err = steps.apply(h, ops, request)
            code(generation_err, "idempotency_conflict")
            test.eq(steps.call(h, "count", {}).total, 1)
        end)

        test.it("publishes immutable versions and lists a board catalog only after activation", function()
            local h = scoped.board(scoped.admin())
            local _, err = invoke(h.call, "list", { board_id = h.id })
            code(err, "plugin_inactive")
            activate(h)
            local first = publish(h, "First")
            local second = publish(h, "Second")
            test.is_true(first.version ~= second.version)
            local listed = assert(invoke(h.call, "list", { board_id = h.id }))
            test.eq(#listed.templates, 2)
            local other = scoped.board(scoped.admin())
            activate(other)
            test.eq(#assert(invoke(other.call, "list", { board_id = other.id })).templates, 0)
        end)

        test.it("publishes under board ADMIN using the existing schema read", function()
            local owner = scoped.admin("app:no_schema_options")
            local h = scoped.board(owner)
            activate(h)
            local _, denied = h.call("schema_options", {})
            test.eq(assert(denied):kind(), errors.PERMISSION_DENIED)
            local schema = steps.call(h, "get_schema", {})
            local first = publish(h, "Current generation")
            test.eq(first.schema_generation, schema.generation)

            local reader = scoped.member()
            assert(h.call("grant", { subject_id = reader.id, mask = 1 }))
            local result, refused = invoke(reader.call, "publish", { board_id = h.id, template_id = "weekly",
                title = "Reader cannot publish", preset = { op = "create", type = "task" } })
            test.is_nil(result)
            test.eq(assert(refused):kind(), errors.PERMISSION_DENIED)
            test.eq(#assert(invoke(reader.call, "list", { board_id = h.id })).templates, 1)
        end)

        test.it("publishes for a board administrator without board READ", function()
            local h = scoped.board(scoped.admin())
            activate(h)
            local admin = scoped.member()
            assert(h.call("grant", { subject_id = admin.id, mask = 8 }))
            local _, denied = admin.call("get_schema", { board_id = h.id })
            test.eq(assert(denied):kind(), errors.PERMISSION_DENIED)
            local published, err = invoke(admin.call, "publish", { board_id = h.id, template_id = "weekly",
                title = "Board admin", preset = { op = "create", type = "task" } })
            assert(published, steps.detail(err))
            test.eq(published.schema_generation, steps.call(h, "get_schema", {}).generation)
        end)

        test.it("declares the fixed catalog kind and recurring action metadata", function()
            local kind = assert(registry.get("kickside.work.templates:attachment"))
            test.eq(kind.meta.class[1], "work_templates")
            test.eq(kind.meta.icon, "tabler:template")
            test.eq(kind.meta.placement.parents[1], "root")
            test.is_true(kind.meta.placement.fixed)
            local action = assert(registry.get(ACTION))
            test.eq(action.meta.group, "Work")
            local port = assert(registry.get("kickside.work.templates:recurring"))
            test.eq(port.data.output_schema.required[1], "id")
        end)

        test.it("lets Work refuse invalid preset values submitted by a WRITE-only executor", function()
            local h = scoped.board(scoped.admin())
            activate(h)
            local preset = publish(h, "Invalid estimate", { title = "Invalid estimate", estimate = "bad" })
            local writer = scoped.member()
            local function executor(op: string, input: unknown): (unknown, error?)
                return writer.call(op, input, h.id)
            end
            assert(h.call("grant", { subject_id = writer.id, mask = 2 }))
            for _, method in ipairs({ "get_schema", "plugin_context" }) do
                local request = { board_id = h.id }
                if method == "plugin_context" then request.plugin = PLUGIN end
                local _, denied = executor("contract_request", { contract = "kickside.work:board",
                    method = method, value = request })
                test.eq(assert(denied):kind(), errors.PERMISSION_DENIED)
            end
            local _, invalid = invoke(executor, "instantiate", { board_id = h.id, template_id = "weekly",
                version = preset.version, key = "invalid-estimate" })
            code(invalid, "invalid_value")
            test.eq(steps.call(h, "count", {}).total, 0)

            local valid = publish(h, "WRITE-only preset")
            local created = assert(invoke(executor, "instantiate", { board_id = h.id, template_id = "weekly",
                version = valid.version, key = "write-only" }))
            test.is_true(created.applied)
            test.eq(assert(steps.get(h, created.outcomes[1].item)).item.values.title, "WRITE-only preset")
        end)

        test.it("checks current board access and hides defaults without static field read access", function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            local fields = declaration.fields :: { Map }
            fields[2].access = { read = {}, write = {} }
            local h = scoped.board(scoped.admin(), declaration)
            activate(h)
            local preset = publish(h, "Hidden estimate", { title = "Visible title", estimate = 7 })
            local member = scoped.member()
            local function reader(op: string, input: unknown): (unknown, error?)
                return member.call(op, input, h.id)
            end
            assert(h.call("grant", { subject_id = member.id, mask = 1 }))
            local request = { board_id = h.id }
            local listed = assert(invoke(reader, "list", request))
            test.eq(listed.templates[1].preset.values.title, "Visible title")
            test.is_nil(listed.templates[1].preset.values.estimate)
            local _, denied = invoke(reader, "archive", { board_id = h.id, template_id = "weekly", version = preset.version })
            test.eq(assert(denied):kind(), errors.PERMISSION_DENIED)
            local _, write_denied = invoke(reader, "instantiate", { board_id = h.id, template_id = "weekly",
                version = preset.version, key = "reader" })
            test.eq(assert(write_denied):kind(), errors.PERMISSION_DENIED)
            local _, field_denied = instantiate(h, preset, "admin")
            code(field_denied, "field_denied")
        end)

        test.it("creates one item through apply, preserves replay after archive, and rejects changed keys", function()
            local h = scoped.board(scoped.admin())
            activate(h)
            local first = publish(h, "First")
            publish(h, "Second")
            local _, forbidden = instantiate(h, first, "bad", { estimate = 4 })
            code(forbidden, "template_override_denied")
            local created = assert(instantiate(h, first, "repeat", { title = "Changed" }))
            local id = assert(created.outcomes[1].item)
            test.eq(assert(h.call("get", { item = { id = id } })).item.values.title, "Changed")
            local _, conflict = instantiate(h, first, "repeat", { title = "Different" })
            code(conflict, "idempotency_conflict")
            assert(invoke(h.call, "archive", { board_id = h.id, template_id = "weekly", version = first.version }))
            test.eq(#assert(invoke(h.call, "list", { board_id = h.id })).templates, 1)
            local replay = assert(instantiate(h, first, "repeat", { title = "Changed" }))
            test.is_true(replay.replayed)
            test.eq(replay.outcomes[1].item, id)
            local _, archived = instantiate(h, first, "new")
            code(archived, "template_archived")
            test.eq(#assert(h.call("query", {})).items, 1)
        end)

        test.it("keeps former Templates keys in the ordinary Work apply namespace", function()
            local h = scoped.board(scoped.admin())
            activate(h)
            local template = publish(h, "Preset")
            local key = "collision"
            local generic = assert(h.call("apply", {
                key = "work-templates/request/" .. tostring(hash.sha256(key)),
                ops = { { op = "create", type = "task", values = { title = "Unrelated item" } } },
            }))
            test.is_true(generic.applied)
            local created = assert(instantiate(h, template, key))
            test.is_true(created.applied)
            test.is_nil(created.replayed)
            test.is_true(created.outcomes[1].item ~= generic.outcomes[1].item)

            local replay = assert(instantiate(h, template, key))
            test.is_true(replay.replayed)
            test.eq(replay.seq, created.seq)
            test.eq(replay.outcomes[1].item, created.outcomes[1].item)
            test.eq(#assert(h.call("query", {})).items, 2)
        end)

        test.it("uses Work's generation fence for fresh creates and keeps successful replays", function()
            local h = scoped.board(scoped.admin())
            activate(h)
            local first = publish(h, "First")
            local receipt = assert(instantiate(h, first, "before"))
            local declaration = fixture.declaration(h.prefix)
            table.remove(declaration.fields :: { Map }, 1)
            for _, item_type in ipairs(declaration.item_types) do table.remove(item_type.fields, 1) end
            declaration.remove = { fields = { "title" } }
            steps.archive_fields(h, declaration)
            assert(h.call("apply_schema", { declaration = fixture.declaration(h.prefix) }))
            local _, stale = instantiate(h, first, "after")
            code(stale, "generation_changed")
            local replay = assert(instantiate(h, first, "before"))
            test.eq(replay.outcomes[1].item, receipt.outcomes[1].item)
        end)

        test.it("replays a pinned occurrence across Core retention policy changes", function()
            local h = scoped.board(scoped.admin())
            local operator = scoped.admin()
            assert(h.call("grant", { subject_id = operator.id, mask = 3 }))
            local route = "/api/threads/" .. h.id .. "/retention"
            local function override(days: integer)
                local response = operator.http("PUT", route, { event_hot_retention_days = days })
                test.eq(response.status, 200, response.raw)
                test.eq(response.body.policy.event_hot_retention_days, days)
            end
            override(60)
            activate(h)
            local first = publish(h, "First")
            publish(h, "Second")
            local occurrence = uuid.v4()
            override(7)
            local created = deliver(h, first, occurrence, 0)
            test.is_true(created.success, tostring(created.error and created.error.code))
            test.eq(created.result, "created")
            test.not_nil(created.dest_ref.id)
            test.is_nil(created.dest_ref.item_id)
            local replay = deliver(h, first, occurrence, 1)
            test.is_true(replay.success)
            test.eq(replay.result, "updated")
            test.eq(replay.dest_ref.id, created.dest_ref.id)
            test.eq(steps.call(h, "count", {}).total, 1)

            override(60)
            local replay_after_override = deliver(h, first, occurrence, 2)
            test.is_true(replay_after_override.success)
            test.eq(replay_after_override.dest_ref.id, created.dest_ref.id)
            test.eq(steps.call(h, "count", {}).total, 1)

            local next_occurrence = deliver(h, first, uuid.v4(), 0)
            test.is_true(next_occurrence.success)
            test.is_true(next_occurrence.dest_ref.id ~= created.dest_ref.id)
            assert(invoke(h.call, "archive", { board_id = h.id, template_id = "weekly", version = first.version }))
            local blocked = deliver(h, first, uuid.v4(), 0)
            test.eq(blocked.success, false)
            test.eq(blocked.error.code, "template_archived")
        end)

        test.it("checks the occurrence executor's current Work permission even when a receipt exists", function()
            local h = scoped.board(scoped.admin())
            activate(h)
            local first = publish(h, "Pinned")
            local member = scoped.member()
            local function writer(op: string, input: unknown): (unknown, error?)
                return member.call(op, input, h.id)
            end
            assert(h.call("grant", { subject_id = member.id, mask = 2 }))
            local occurrence = uuid.v4()
            local created = deliver(h, first, occurrence, 0, writer)
            test.is_true(created.success, tostring(created.error))
            assert(h.call("revoke", { subject_id = member.id }))
            local refused = deliver(h, first, occurrence, 1, writer)
            test.eq(refused.success, false)
            test.eq(refused.error.kind, errors.PERMISSION_DENIED)
            test.eq(refused.error.code, "template_board_access_failed")
            test.eq(refused.error.details.code, refused.error.code)
            test.eq(#assert(h.call("query", {})).items, 1)
        end)

        test.it("selects a page of distinct request boards in one repository query", function()
            local h = scoped.board(scoped.admin())
            activate(h)
            local template = publish(h, "Request board")
            assert(instantiate(h, template, "first"))
            assert(instantiate(h, template, "second"))
            local handle = assert(sql.get("app:db"))
            local queries = 0
            local recording: unknown = { query = function(_, statement, params)
                queries = queries + 1
                return handle:query(statement, params)
            end }
            local page, err = requests.boards(recording :: sql.DB, "", 32)
            handle:release()
            assert(page, steps.detail(err))
            local matches = 0
            for i, id in ipairs(page) do
                if i > 1 then test.is_true(page[i - 1] < id) end
                if id == h.id then matches = matches + 1 end
            end
            test.eq(matches, 1)
            test.eq(queries, 1)
        end)

        test.it("replays a pinned request after archive retirement and attachment teardown", function()
            local h = scoped.board(scoped.admin())
            local attachment = activate(h)
            local first = publish(h, "First")
            local second = publish(h, "Second")
            local created = assert(instantiate(h, first, "receipt", { title = "Result" }))
            assert(invoke(h.call, "archive", { board_id = h.id, template_id = "weekly", version = first.version }))
            local events = catalog_events(h, attachment)
            local archived = assert(events[#events])
            test.eq(archived.type, "kickside.work.templates.events:template.archived")
            local db = assert(sql.get("app:db"))
            local retired, err = catalog.retire(db, attachment, archived.seq :: integer, 1)
            assert(db:release())
            test.is_nil(err)
            test.eq(retired, 1)
            local replay, replay_err = instantiate(h, first, "receipt", { title = "Result" })
            assert(replay, steps.detail(replay_err))
            test.is_true(replay.replayed)
            test.eq(replay.outcomes[1].item, created.outcomes[1].item)
            assert(h.call("apply_schema", { declaration = { plugins = {} } }))
            steps.detached(h, attachment)
            local detached = assert(instantiate(h, first, "receipt", { title = "Result" }))
            test.is_true(detached.replayed)
            test.eq(detached.seq, created.seq)
            local _, version_err = instantiate(h, second, "receipt", { title = "Result" })
            code(version_err, "idempotency_conflict")
            local _, override_err = instantiate(h, first, "receipt", { title = "Changed" })
            code(override_err, "idempotency_conflict")
            local _, new_err = instantiate(h, first, "fresh", { title = "Result" })
            code(new_err, "plugin_inactive")
            test.eq(#assert(h.call("query", {})).items, 1)
        end)

        test.it("uses Work receipt evidence for operator replay through catalog teardown", function()
            local h = scoped.board(scoped.admin())
            local attachment = activate(h)
            local first = publish(h, "First")
            local identity = uuid.v4()
            test.is_true(deliver(h, first, identity, 0).success)
            assert(h.call("apply_schema", { declaration = { plugins = {} } }))
            steps.detached(h, attachment)
            local replay = deliver(h, first, identity, 1)
            test.is_true(replay.success, tostring(replay.error and replay.error.code))
            local missing = deliver(h, first, uuid.v4(), 1)
            test.is_false(missing.success)
            test.eq(missing.error.code, "template_replay_unavailable")
            test.eq(#assert(h.call("query", {})).items, 1)
        end)

        test.it("retires only submitted requests at or below the receipt boundary", function()
            local h = scoped.board(scoped.admin())
            activate(h)
            local preset = publish(h, "Retired request")
            local first = assert(instantiate(h, preset, "retired"))
            local later = assert(instantiate(h, preset, "retained"))
            local boundary = first.seq :: integer
            test.is_true(later.seq > boundary)
            local db = assert(sql.get("app:db"))
            local premature, before_err = requests.retire(db, h.id, boundary - 1, 10)
            local retired, retire_err = requests.retire(db, h.id, boundary, 10)
            local repeated, repeat_err = requests.retire(db, h.id, boundary, 10)
            assert(db:release())
            test.is_nil(before_err)
            test.is_nil(retire_err)
            test.is_nil(repeat_err)
            test.eq(premature, 0)
            test.eq(retired, 1)
            test.eq(repeated, 0)
            local replay = assert(instantiate(h, preset, "retained"))
            test.is_true(replay.replayed)
            test.eq(replay.outcomes[1].item, later.outcomes[1].item)
        end)

        test.it("expires uncommitted claims at their own deadline in bounded pages", function()
            local h = scoped.board(scoped.admin("app:no_work_apply"))
            activate(h)
            local preset = publish(h, "Interrupted apply")
            local since = time.now():unix_nano() // 1000000
            for _, key in ipairs({ "interrupted-first", "interrupted-second" }) do
                local result, err = instantiate(h, preset, key)
                test.is_nil(result)
                test.eq(assert(err):kind(), errors.PERMISSION_DENIED)
            end
            test.eq(steps.call(h, "count", {}).total, 0)
            local db = assert(sql.get("app:db"))
            local earliest = assert(requests.next_claim_deadline(db))
            test.is_true(earliest > since)
            test.eq(assert(requests.retire_claims(db, earliest - 1, 1)), 0)
            local later = time.now():unix_nano() // 1000000 + earliest - since
            test.eq(assert(requests.retire_claims(db, later, 1)), 1)
            test.eq(assert(requests.retire_claims(db, later, 1)), 1)
            test.eq(assert(requests.retire_claims(db, later, 1)), 0)
            assert(db:release())
        end)

        test.it("expires archived versions, emits complete publication facts, and drops versions on plugin teardown", function()
            local h = scoped.board(scoped.admin())
            local attachment = activate(h)
            local first = publish(h, "First")
            local second = publish(h, "Second")
            local emit = { board_id = h.id, template_id = "weekly", version = first.version }
            assert(invoke(h.call, "archive", emit))
            assert(invoke(h.call, "archive", emit))
            local events = catalog_events(h, attachment)
            local published, archived = 0, 0
            local boundary = 0
            for _, event in ipairs(events) do
                if event.type == "kickside.work.templates.events:template.published" then
                    local record = assert(json.decode(event.body :: string))
                    local template = record.version == first.version and first or second
                    test.eq(record.version, template.version)
                    test.eq(record.title, template.title)
                    test.eq(record.schema_generation, template.schema_generation)
                    test.eq(record.preset.op, template.preset.op)
                    test.eq(record.preset.values.title, template.preset.values.title)
                    test.eq(record.override_fields[1], template.override_fields[1])
                    published = published + 1
                end
                if event.type == "kickside.work.templates.events:template.archived" then
                    archived = archived + 1
                    boundary = event.seq :: integer
                end
            end
            test.eq(published, 2)
            test.eq(archived, 1)
            local db = assert(sql.get("app:db"))
            local premature, before_err = catalog.retire(db, attachment, boundary - 1, 10)
            assert(db:release())
            test.is_nil(before_err)
            test.eq(premature, 0)
            local _, retained = instantiate(h, first, "still-archived")
            code(retained, "template_archived")
            local db = assert(sql.get("app:db"))
            local retired, retire_err = catalog.retire(db, attachment, boundary, 10)
            assert(db:release())
            test.is_nil(retire_err)
            test.eq(retired, 1)
            local _, expired = instantiate(h, first, "expired")
            code(expired, "template_version_not_found")
            test.is_true(assert(instantiate(h, second, "active")).applied)
            local components = assert(h.call("components", { component_id = attachment })) :: { Map }
            test.eq(#components, 1)
            assert(h.call("apply_schema", { declaration = { plugins = {} } }))
            steps.detached(h, attachment)
            test.is_true(activate(h) ~= attachment)
            local _, missing = instantiate(h, second, "new-attachment")
            code(missing, "template_version_not_found")
        end)

        test.it("installs the recurring task under the board and runs pinned creates as the installer", function()
            local h = scoped.board(scoped.admin())
            activate(h)
            local first = publish(h, "Pinned title")
            local second = publish(h, "Other title")
            local installed = automation(h, { board_id = h.id, version = first.version })
            local id = assert(installed.id or installed.component_id) :: string
            local installed_component = automation(h, { op = "component", automation_id = id })
            test.eq(installed_component.parent_id, h.id)
            local function control(action: string, key: string)
                automation(h, { op = "control", automation_id = id, control = action, request_id = key })
            end
            steps.wait_for_board(h.id, "the pinned recurring item", function()
                control("run_now", "first-occurrence")
            end, function(): boolean
                local items = assert(h.call("query", {})).items
                return #items == 1 and items[1].values.title == "Pinned title"
            end)
            local item = assert(h.call("query", {})).items[1]
            local history = assert(h.call("list_history", { item = { id = item.id } })).entries
            local created = history[#history]
            test.eq(created.kind, "created")
            test.eq(created.actor, h.actor:id())
            control("run_now", "first-occurrence")
            control("pause", "pause")
            automation(h, { op = "reconfigure", automation_id = id, board_id = h.id,
                version = second.version, overrides = { title = "Reconfigured" } })
            control("resume", "resume")
            steps.wait_for_board(h.id, "the reconfigured recurring item", function()
                control("run_now", "second-occurrence")
            end, function(): boolean
                local items = assert(h.call("query", {})).items
                return #items == 2 and items[2].values.title == "Reconfigured"
            end)
        end)

        test.it("refuses to delete a board with a live recurring task", function()
            local h = scoped.board(scoped.admin())
            activate(h)
            local first = publish(h, "Pinned title")
            local installed = automation(h, { board_id = h.id, version = first.version })
            local id = assert(installed.id or installed.component_id) :: string

            local result, err = h.call("contract_request", {
                contract = "kickside.work:board", method = "delete", value = { board_id = h.id },
            })
            test.is_nil(result)
            test.eq(assert(err):kind(), errors.CONFLICT)
            test.eq(automation(h, { op = "component", automation_id = id }).parent_id, h.id)
        end)
    end)
end) }
