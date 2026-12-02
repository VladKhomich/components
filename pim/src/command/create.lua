-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- The catalog creation authority. A request owns one actor-scoped,
-- deterministic component id. Only a fully validated declaration can reach
-- registration, and only the registration winner can commit it.
local failure = require("failure")
local component = require("component")
local hash = require("hash")
local identity = require("identity")
local security = require("security")
local consts = require("consts")
local envelope = require("envelope")
local component_types=require("component_types")
local json = require("json")
local threads = require("threads")
local writer = require("writer")
local schema_commands = require("schema_commands")
local database = require("database")
local catalog_repo = require("catalog_repo")
local types = require("types")
local persist_types = require("persist_types")
local values = require("values")
local ui_app = require("ui_app")

local M = {}

local ICON = "tabler:packages"

local trim = require("trim_text").trim

local invalid = failure.invalid

-- catalog_id derives the caller's catalog id for an idempotency key.
function M.catalog_id(key: string): (string?, error?)
    local actor = security.actor()
    if not actor then return nil, failure.authentication_required() end
    return identity.catalog_id(actor:id(), key)
end

local function existing(catalog_id: string, fingerprint: string): (boolean?, error?)
    local rows, err = component.query({ component_ids = { catalog_id }, limit = 1 })
    if err then return nil, failure.coded(err, "catalog_lookup_failed") end
    local row = rows and rows[1]
    if not row then return false, nil end
    local context, cerr = component.get_context(catalog_id, component.ACCESS.ADMIN)
    if cerr then return nil, failure.coded(cerr, "catalog_access_denied") end
    if row.impl_id ~= consts.CATALOG_IMPL or not context or context.pim_creation_fingerprint ~= fingerprint then
        return nil, errors.new({ kind = errors.CONFLICT, retryable = false,
            message = "catalog id has no matching creation request", details = { code = "idempotency_conflict" } })
    end
    return database.with_db(function(db: persist_types.Executor): (boolean?, error?)
        local present, err = catalog_repo.exists(db, catalog_id)
        if err then return nil, err end
        if not present then return nil, failure.catalog_not_initialized() end
        return true, nil
    end)
end

function M.create(input: types.CreateRequest): (types.CreateResult?, error?)
    local key = trim(input.idempotency_key)
    if key == "" then return nil, invalid("idempotency_key is required") end
    if #key > 255 then return nil, invalid("idempotency_key must be at most 255 characters") end
    local title = trim(input.title)
    if title == "" then title = "Catalog" end
    local parent_id = trim(input.parent_id)
    local catalog_id, id_err = M.catalog_id(key)
    if not catalog_id then return nil, id_err end

    local schema_request: types.SchemaRequest = { declaration = input.declaration or {}, plugin_configs = input.plugin_configs }
    local fingerprint, herr = hash.sha256(values.canonical({
        title = title, parent_id = parent_id, schema = schema_request, pack = input.pack, ui_app = input.ui_app,
    }))
    if herr or not fingerprint then return nil, herr or failure.corrupt("catalog creation fingerprint is missing") end
    local found, ferr = existing(catalog_id, fingerprint)
    if ferr then return nil, ferr end
    if found then return { catalog_id = catalog_id, title = title, generation = 1, replayed = true }, nil end

    local binding, binding_err = ui_app.validate(input.ui_app, input.pack)
    if binding_err then return nil, binding_err end

    local plan, serr = schema_commands.prepare_initial_schema(catalog_id, schema_request)
    if serr or not plan then return nil, serr end

    local service, oerr = component.get_service()
    if oerr then return nil, oerr end
    if not service then return nil, failure.corrupt("component service is missing") end
    local actor_id = (security.actor() :: security.Actor):id()
    local attrs, aerr = json.encode({ owner_principal = { kind = "user", id = actor_id }, user_ids = { actor_id } })
    if aerr or not attrs then return nil, aerr or failure.corrupt("catalog thread attributes are missing") end
    local parent = parent_id ~= "" and parent_id or nil
    local raw, rawerr = service:register({
        component_id = catalog_id, impl_id = consts.CATALOG_IMPL, parent_id = parent,
        private_context = { pim_creation_fingerprint = fingerprint },
        thread = { thread_class = consts.THREAD_CLASS, attrs = attrs, parent_id = parent },
        meta = { title = title, icon = ICON, type = "thread", thread_class = consts.THREAD_CLASS, pim_ui_app = binding },
    })
    local cerr = (rawerr :: error?) or envelope.error_of(raw :: component_types.ServiceEnvelope?, "register")
    if cerr then
        if cerr:kind() ~= errors.CONFLICT or (cerr:details() or {}).code ~= "component_already_exists" then
            return nil, failure.coded(cerr, "catalog_create_failed")
        end
        local winner, werr = existing(catalog_id, fingerprint)
        if werr then return nil, werr end
        if not winner then return nil, failure.coded(cerr, "catalog_create_failed") end
        return { catalog_id = catalog_id, title = title, generation = 1, replayed = true }, nil
    end

    local client,terr=threads.open()
    if terr or not client then return nil,terr end
    local _, terr=threads.ensure(client,{component_id=catalog_id,impl_id=consts.CATALOG_IMPL,thread_class=consts.THREAD_CLASS})
    if terr then return nil,terr end

    local commit_err = writer.commit_initial_schema(client, catalog_id, plan)
    if commit_err then return nil, failure.coded(commit_err, "catalog_initialize_failed") end
    return { catalog_id = catalog_id, title = title, generation = 1, replayed = false }, nil
end

return M
