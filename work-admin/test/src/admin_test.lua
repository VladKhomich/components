-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local session = require("session")
local fixture = require("fixture")
local json = require("json")
local uuid = require("uuid")
local registry = require("registry")
local fs = require("fs")
local http_client = require("http_client")
local gateway = require("gateway")
local function board(owner: session.Session): string
    local response = owner.post("/work/boards", { title = "Administration", declaration = fixture.declaration(), idempotency_key = uuid.v4() })
    test.eq(response.status, 200, json.encode(response.body))
    return response.body.data.board_id :: string
end
local function path(id: string, method: string): string return "/work-admin/boards/" .. id .. "/" .. method end
local function score_type(options: { unknown }): { [string]: unknown }
    for _, candidate in ipairs(options) do
        local desc = candidate :: { [string]: unknown }
        if desc.id == "app:score_type" then return desc end
    end
    error("expected the installed Score field type")
end
local function cases()
    test.describe("administration module boundaries", function()
        test.it("announces and serves administration, board settings and shared defaults composition", function()
            local member, outsider = session.member(), session.outsider()
            local bundle = assert(fs.get("kickside.work.admin:ui_fs"))
            for _, name in ipairs({ "admin", "board_settings", "defaults" }) do
                local id = "kickside.work.admin:" .. name
                local entry = assert(registry.get(id))
                test.eq(entry.meta.type, "view.component")
                test.is_true(entry.meta.announced); test.is_true(entry.meta.auto_register)
                test.is_true(member.allows("access", id)); test.is_false(outsider.allows("access", id))
                local exists, exists_err = bundle:exists(entry.meta.entry_point :: string)
                test.is_nil(exists_err)
                test.is_true(exists)
                local response, err = http_client.request("GET", gateway.url("/kickside-work-admin/" .. entry.meta.entry_point))
                test.is_nil(err, tostring(err)); test.eq(response.status_code, 200)
                test.is_true(#response.body > 100)
            end
            for _, name in ipairs({ "index.js", "board.js", "list.js", "table.js", "backlog.js" }) do
                test.is_false(bundle:exists(name), "consumer bundle must not ship: " .. name)
            end
            test.is_false(member.allows("access", "kickside.work.admin.api:unlisted.endpoint"))
            test.is_false(member.allows("funcs.call", "kickside.work.admin.api:unlisted.endpoint"))
        end)
        test.it("requires a session and board read access before configuration discovery", function()
            local owner, stranger, outsider = session.admin(), session.member(), session.outsider()
            local id = board(owner)
            test.eq(session.get(path(id, "options")).status, 401)
            test.eq(stranger.get(path(id, "options")).status, 403)
            test.eq(outsider.get(path(id, "options")).status, 403)
            local response = owner.get(path(id, "options"))
            test.eq(response.status, 200, json.encode(response.body))
            test.is_true(response.body.data.access.admin)
            test.not_nil(response.body.data.schema_options.plugins)
            test.not_nil(response.body.data.schema_options.field_types)
            test.is_nil(response.body.data.panels); test.is_nil(response.body.data.cards)
        end)
        test.it("keeps independent board access and hides configuration options from readers and writers", function()
            local owner = session.admin()
            local id = board(owner)
            for _, mask in ipairs({ 1, 3, 9 }) do
                local user = session.member()
                assert(owner.call("grant", { subject_id = user.id, mask = mask }, id))
                local response = user.get(path(id, "options"))
                test.eq(response.status, 200, json.encode(response.body))
                test.eq(response.body.data.access.read, true)
                test.eq(response.body.data.access.write, mask == 3)
                test.eq(response.body.data.access.admin, mask == 9)
                if mask ~= 9 then
                    test.eq(#response.body.data.schema_options.plugins, 0)
                    test.eq(#response.body.data.schema_options.field_types, 0)
                end
            end
        end)
        test.it("plans an integer custom field using the descriptor from the options helper", function()
            local owner = session.admin()
            local id = board(owner)
            local response = owner.get(path(id, "options"))
            test.eq(response.status, 200, json.encode(response.body))
            local data = response.body.data
            local descriptor = score_type(data.schema_options.field_types)
            test.eq(descriptor.title, "Score")
            test.eq(descriptor.form, "int")
            test.eq(#descriptor.indexes, 1)
            test.eq(descriptor.indexes[1], "number")
            local schema = descriptor.config_schema
            test.eq(schema.type, "object")
            test.eq(#schema.required, 1)
            test.eq(schema.required[1], "limit")
            test.eq(schema.properties.limit.type, "integer")
            test.eq(schema.properties.limit.minimum, 1)
            local plan = owner.post("/work/boards/" .. id .. "/plan_schema", {
                expected_generation = 1,
                declaration = {
                    plugins = { { use = "app:ui_plugin" } },
                    fields = { { code = "score", type = descriptor.id, form = descriptor.form, index = descriptor.indexes[1], config = { limit = 5 } } },
                },
            })
            test.eq(plan.status, 200, json.encode(plan.body))
            test.eq(#plan.body.data.refused, 0, json.encode(plan.body))
        end)
        test.it("discovers access and applies a schema over an empty first generation", function()
            local owner = session.admin()
            local created = owner.post("/work/boards", { title = "Empty", idempotency_key = uuid.v4() })
            test.eq(created.status, 200, json.encode(created.body))
            test.eq(created.body.data.generation, 1)
            local id = created.body.data.board_id :: string
            local options = owner.get(path(id, "options"))
            test.eq(options.status, 200, json.encode(options.body))
            test.is_true(options.body.data.access.admin)
            local data = options.body.data
            test.eq(data.schema_options.generation, 1)
            test.is_true(data.schema_options.as_of > 0)
            test.eq(score_type(data.schema_options.field_types).form, "int")
            test.eq(data.schema_options.guards[1].id, "app:admin_check")
            test.eq(data.schema_options.scopes[1].id, "app:admin_filter")
            test.eq(data.schema_options.ui_apps[1].id, "app:admin_board_app")
            local request = { declaration = { key_prefix = "INITIAL" }, expected_generation = 1 }
            local plan = owner.post("/work/boards/" .. id .. "/plan_schema", request)
            test.eq(plan.status, 200, json.encode(plan.body))
            request.key = uuid.v4()
            local applied = owner.post("/work/boards/" .. id .. "/apply_schema", request)
            test.eq(applied.status, 200, json.encode(applied.body))
            test.eq(applied.body.data.generation, 2)
        end)
        test.it("resolves display names only for a board administrator", function()
            local owner, reader, stranger, outsider = session.admin(), session.member(), session.member(), session.outsider()
            local id = board(owner)
            local request = { refs = { { type = "user", id = owner.id } } }
            assert(owner.call("grant", { subject_id = reader.id, mask = 3 }, id))
            for _, denied in ipairs({ reader, stranger, outsider }) do test.eq(denied.post(path(id, "principal_labels"), request).status, 403) end
            local response = owner.post(path(id, "principal_labels"), request)
            test.eq(response.status, 200, json.encode(response.body))
            test.eq(response.body.data.principals[1].label, "Work test user")
            assert(owner.call("grant", { subject_id = reader.id, mask = 9 }, id))
            test.eq(reader.post(path(id, "principal_labels"), request).status, 200)
        end)
        test.it("resolves people and groups on a board that also grants access to its execution service", function()
            local owner = session.admin()
            local id = board(owner)
            local group_id = "kickside.security.groups:members"
            local share_path = "/component-access/share/" .. id
            local shared = owner.post(share_path, {
                subject_type = "group", subject_id = group_id, access_mask = 1,
            })
            test.eq(shared.status, 200, json.encode(shared.body))

            local access = owner.get("/component-access/grants/" .. id)
            test.eq(access.status, 200, json.encode(access.body))
            local grants = {}
            for _, grant in ipairs(access.body.access) do
                grants[grant.subject_type] = grant.subject_id
            end
            test.eq(grants.user, owner.id)
            test.eq(grants.group, group_id)
            test.eq(grants.service, "kickside.work.execution")

            local endpoint = path(id, "principal_labels")
            local refs = { { type = "user", id = grants.user }, { type = "group", id = grants.group } }
            local labels = owner.post(endpoint, { refs = refs })
            refs[#refs + 1] = { type = "service", id = grants.service }
            local mixed = owner.post(endpoint, { refs = refs })
            local revoked = owner.post(share_path, { subject_type = "group", subject_id = group_id, action = "revoke" })
            test.eq(revoked.status, 200, json.encode(revoked.body))

            test.eq(labels.status, 200, json.encode(labels.body))
            local by_type = {}
            for _, principal in ipairs(labels.body.data.principals) do by_type[principal.type] = principal.label end
            test.eq(by_type.user, "Work test user")
            test.eq(by_type.group, "Member")

            test.eq(mixed.status, 400, json.encode(mixed.body))
            test.eq(mixed.body.details.code, "invalid_principal_refs")
        end)
        test.it("validates principal references and their bounded batch size", function()
            local owner = session.admin()
            local id = board(owner)
            for _, request in ipairs({ {}, { refs = { false } }, { refs = { { type = "service", id = "unknown" } } }, { refs = { { type = "user", id = "" } } } }) do
                test.eq(owner.post(path(id, "principal_labels"), request).status, 400)
            end
            local refs = {}
            for _ = 1, 200 do refs[#refs + 1] = { type = "user", id = owner.id } end
            local endpoint = path(id, "principal_labels")
            test.eq(owner.post(endpoint, { refs = refs }).status, 200)
            refs[201] = refs[200]
            local oversized = owner.post(endpoint, { refs = refs })
            test.eq(oversized.status, 400)
            test.eq(oversized.body.details.code, "invalid_principal_refs")
            test.eq(owner.post_raw(endpoint, '{"refs":{}}').status, 400)
            test.eq(owner.post_raw(endpoint, '{"refs":[]}').status, 200)
        end)
    end)
end
return { run = test.run_cases(cases) }
