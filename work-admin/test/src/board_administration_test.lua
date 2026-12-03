-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local session = require("session")
local fixture = require("fixture")
local json = require("json")
local uuid = require("uuid")

local function board(owner: session.Session): (string, string)
    local declaration = fixture.declaration()
    local response = owner.post("/work/boards", {
        title = "Configured board", declaration = declaration, idempotency_key = (uuid.v4()),
    })
    test.eq(response.status, 200, json.encode(response.body))
    return response.body.data.board_id :: string, declaration.key_prefix :: string
end

local function cases()
    test.describe("Work board administration boundaries", function()
        test.it("resolves people and groups on a board that also grants access to its execution service", function()
            local owner = session.admin()
            local id = board(owner)
            local group_id = "kickside.security.groups:members"
            local shared = owner.post("/component-access/share/" .. id, {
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

            local endpoint = "/work-admin/boards/" .. id .. "/principal_labels"
            local refs = { { type = "user", id = grants.user }, { type = "group", id = grants.group } }
            local labels = owner.post(endpoint, { refs = refs })
            test.eq(labels.status, 200, json.encode(labels.body))
            local by_type = {}
            for _, principal in ipairs(labels.body.data.principals) do by_type[principal.type] = principal.label end
            test.eq(by_type.user, "Work test user")
            test.eq(by_type.group, "Member")

            refs[#refs + 1] = { type = "service", id = grants.service }
            local mixed = owner.post(endpoint, { refs = refs })
            test.eq(mixed.status, 400, json.encode(mixed.body))
            test.eq(mixed.body.details.code, "invalid_principal_refs")
        end)

        test.it("rejects malformed and oversized principal reference arrays", function()
            local owner = session.admin()
            local id = board(owner)
            local path = "/work-admin/boards/" .. id .. "/principal_labels"
            local oversized = {}
            for i = 1, 201 do oversized[i] = { type = "user", id = owner.id } end
            for _, refs in ipairs({
                { owner = { type = "user", id = owner.id } },
                { { type = "unknown", id = owner.id } },
                { { type = "user", id = "" } },
                oversized,
            }) do
                local response = owner.post(path, { refs = refs })
                test.eq(response.status, 400, json.encode(response.body))
                test.eq(response.body.kind, errors.INVALID)
                test.eq(response.body.details.code, "invalid_principal_refs")
            end
        end)

        test.it("requires READ on the options endpoint independently of the ADMIN contract", function()
            local owner, administrator = session.admin(), session.admin()
            local id = board(owner)
            assert(owner.call("grant", { subject_id = administrator.id, mask = 8 }, id))
            local plan, plan_err = administrator.call("plan_schema", { declaration = {} }, id)
            test.is_nil(plan_err, tostring(plan_err))
            test.not_nil(plan)
            local options, err = administrator.call("schema_options", {}, id)
            test.is_nil(err, tostring(err))
            test.not_nil(options)
            local response = administrator.get("/work-admin/boards/" .. id .. "/options")
            test.eq(response.status, 403, json.encode(response.body))
            test.eq(response.body.kind, errors.PERMISSION_DENIED)
            test.eq(response.body.details.code, "board_access_denied")
            local _, read_err = administrator.call("get_schema", {}, id)
            test.not_nil(read_err)
            test.eq(read_err:kind(), errors.PERMISSION_DENIED)
            local reader = session.member()
            assert(owner.call("grant", { subject_id = reader.id, mask = 1 }, id))
            local _, denied = reader.call("schema_options", {}, id)
            test.not_nil(denied)
            test.eq(denied:kind(), errors.PERMISSION_DENIED)
        end)

        test.it("returns a coded invalid error for a blank board id", function()
            local owner = session.admin()
            local base = "/work-admin/boards/%20"
            for _, response in ipairs({ owner.get(base .. "/options"), owner.post(base .. "/principal_labels", { refs = {} }) }) do
                test.eq(response.status, 400, json.encode(response.body))
                test.eq(response.body.kind, errors.INVALID)
                test.eq(response.body.details.code, "board_id_required")
            end
        end)

        test.it("does not list a board after creation refuses a duplicate prefix", function()
            local owner = session.admin()
            local _, prefix = board(owner)
            local title = "Rejected board " .. uuid.v4()
            local key = uuid.v4()
            local response = owner.post("/work/boards", {
                title = title, declaration = { key_prefix = prefix }, idempotency_key = key,
            })
            test.eq(response.status, 400, json.encode(response.body))
            test.eq(response.body.details.code, "key_prefix_taken", json.encode(response.body))
            local listed = owner.get("/work/boards")
            test.eq(listed.status, 200, json.encode(listed.body))
            for _, entry in ipairs(listed.body.data.boards) do
                test.is_true(entry.title ~= title, json.encode(entry))
            end
            local corrected = owner.post("/work/boards", {
                title = title, declaration = fixture.declaration(), idempotency_key = key,
            })
            test.eq(corrected.status, 200, json.encode(corrected.body))
        end)

        test.it("leaves the create key available after an invalid first declaration", function()
            local owner = session.admin()
            local key = uuid.v4()
            local response = owner.post("/work/boards", {
                title = "Invalid board", declaration = { key_prefix = "?" }, idempotency_key = key,
            })
            test.eq(response.status, 400, json.encode(response.body))
            local corrected = owner.post("/work/boards", {
                title = "Corrected board", declaration = fixture.declaration(), idempotency_key = key,
            })
            test.eq(corrected.status, 200, json.encode(corrected.body))
        end)

        test.it("refuses options for a saved view ID even when its owner has access", function()
            local owner = session.admin()
            local id = board(owner)
            local created = owner.post("/work/boards/" .. id .. "/views", {
                title = "Personal view", view = { type = "list" }, personal = true,
            })
            test.eq(created.status, 200, json.encode(created.body))
            local foreign = owner.get("/work-admin/boards/" .. created.body.data.view_id .. "/options")
            test.eq(foreign.status, 404, json.encode(foreign.body))
            test.eq(foreign.body.details.code, "board_not_found")
        end)

        test.it("plans a change for the visibility removal submitted by Work Admin", function()
            local owner = session.admin()
            local id = board(owner)
            local path = "/work/boards/" .. id
            local applied = owner.post(path .. "/apply_schema", {
                declaration = { visibility = { field = "title", levels = {
                    { id = "restricted", holders = { { user = owner.id } } },
                } } }, expected_generation = 1, key = (uuid.v4()),
            })
            test.eq(applied.status, 200, json.encode(applied.body))
            local loaded = owner.post(path .. "/get_schema", {})
            test.eq(loaded.status, 200, json.encode(loaded.body))
            local draft = loaded.body.data.declaration
            test.not_nil(draft.visibility)
            draft.visibility = nil
            local omitted = owner.post(path .. "/plan_schema", {
                declaration = draft, expected_generation = loaded.body.data.generation,
            })
            test.eq(omitted.status, 200, json.encode(omitted.body))
            test.eq(omitted.body.data.class, "unchanged")
            draft.remove = { visibility = true }
            local plan = owner.post(path .. "/plan_schema", {
                declaration = draft, expected_generation = loaded.body.data.generation,
            })
            test.eq(plan.status, 200, json.encode(plan.body))
            test.eq(plan.body.data.class, "semantic")
            test.eq(plan.body.data.changes[1].what, "visibility")
            local cleared = owner.post(path .. "/apply_schema", {
                declaration = draft, expected_generation = loaded.body.data.generation, key = (uuid.v4()),
            })
            test.eq(cleared.status, 200, json.encode(cleared.body))
            local reloaded = owner.post(path .. "/get_schema", {})
            test.eq(reloaded.status, 200, json.encode(reloaded.body))
            test.is_nil(reloaded.body.data.declaration.visibility)
            test.is_nil(reloaded.body.data.compiled.visibility)
        end)

        test.it("plans the installed integer field selected for a new field in Work Admin", function()
            local owner = session.admin()
            local id = board(owner)
            local path = "/work/boards/" .. id
            local activated = owner.post(path .. "/apply_schema", {
                declaration = { plugins = { { use = "app:settings_plugin" } } },
                expected_generation = 1, key = (uuid.v4()),
            })
            test.eq(activated.status, 200, json.encode(activated.body))
            local options = owner.get("/work-admin/boards/" .. id .. "/options")
            test.eq(options.status, 200, json.encode(options.body))
            local installed = false
            test.eq(type(options.body.data.access), "table")
            for _, alias in ipairs({ "guards", "filters", "board_apps", "installed_types" }) do
                test.is_nil(options.body.data[alias], alias)
            end
            for _, field in ipairs(options.body.data.schema_options.field_types) do
                if field.id == "app:settings_integer_field" then installed = true end
            end
            test.is_true(installed)
            local field: { [string]: unknown } = { code = "quantity", type = "app:settings_integer_field", cardinality = "one" }
            local selected = owner.post(path .. "/plan_schema", { declaration = { fields = { field } }, expected_generation = 2 })
            test.eq(selected.status, 200, json.encode(selected.body))
            local applied = owner.post(path .. "/apply_schema", {
                declaration = { fields = { field } }, expected_generation = 2, key = (uuid.v4()),
            })
            test.eq(applied.status, 200, json.encode(applied.body))
            local loaded = owner.post(path .. "/get_schema", {})
            test.eq(loaded.status, 200, json.encode(loaded.body))
            local compiled
            for _, candidate in ipairs(loaded.body.data.compiled.fields) do
                if candidate.code == "quantity" then
                    compiled = candidate
                    break
                end
            end
            assert(compiled, "expected the compiled quantity field")
            test.eq(compiled.form, "int")
        end)

        test.it("advertises the configuration for installed reference and measurement fields", function()
            local owner = session.admin()
            local id = board(owner)
            local path = "/work/boards/" .. id
            local activated = owner.post(path .. "/apply_schema", {
                declaration = { plugins = { { use = "app:settings_plugin" } } },
                expected_generation = 1, key = (uuid.v4()),
            })
            test.eq(activated.status, 200, json.encode(activated.body))
            local options = owner.get("/work-admin/boards/" .. id .. "/options")
            test.eq(options.status, 200, json.encode(options.body))
            local types = {}
            for _, field in ipairs(options.body.data.schema_options.field_types) do types[field.id] = field end
            local ref, measure = types["app:settings_reference_field"], types["app:settings_quantity_field"]
            test.eq(ref.form, "ref")
            test.eq(ref.config_schema.properties.target.type, "string")
            test.eq(measure.form, "quantity")
            test.eq(measure.config_schema.properties.units.type, "object")
            local selected = owner.post(path .. "/plan_schema", { expected_generation = 2, declaration = { fields = {
                { code = "external_ref", type = ref.id, config = { target = "app:record" } },
                { code = "mass", type = measure.id, config = { canonical = "kg", units = { kg = "1" } } },
            } } })
            test.eq(selected.status, 200, json.encode(selected.body))
        end)
    end)
end

return { run = test.run_cases(cases) }
