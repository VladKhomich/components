-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Attachments belong to the catalog lifecycle and hold each plugin's private state.
local hash = require("hash")
local component = require("component")
local database = require("database")
local registration = require("registration")
local creation_repo = require("creation_repo")
local uuid = require("uuid")
local component_types=require("component_types")
local envelope = require("envelope")
local types = require("types")
local registry = require("registry")
local values = require("values")
local M = {}

function M.id(catalog_id: string, plugin: string, generation: integer): (string?, error?)
    local digest, err = hash.sha256("kickside.pim.plugin.attachment\0" .. plugin .. "\0" .. catalog_id .. "\0" .. generation)
    if err then return nil, errors.wrap(err, "plugin attachment identity") end
    local hex = tostring(digest):gsub("[^a-fA-F0-9]", ""):lower():sub(1, 32)
    hex = hex:sub(1, 12) .. "5" .. hex:sub(14, 16) .. "8" .. hex:sub(18)
    return table.concat({ hex:sub(1, 8), hex:sub(9, 12), hex:sub(13, 16), hex:sub(17, 20), hex:sub(21, 32) }, "-"), nil
end

function M.ensure(catalog_id: string, plugin_id: string, generation: integer, kind: string, title: string?, config: types.JsonObject, expected_id: string?): (string?, boolean?, error?)
    local id, ierr = M.id(catalog_id, plugin_id, generation)
    if ierr or not id then return nil, nil, ierr end
    local rows, rerr = component.list_system({ component_ids = { id }, include = { meta = true, private_context = true }, limit = 1 })
    if rerr then return nil, nil, rerr end
    local row = rows and rows[1]
    local request={plugin=plugin_id,generation=generation,kind=kind}
    if row then
        local proven, perr = database.with_db(function(ex)
            return creation_repo.proves(ex, catalog_id, id, request, (row.private_context or {}).pim_creation)
        end)
        if perr then return nil,nil,perr end
        if not proven then return nil,nil,errors.new({kind=errors.CONFLICT,retryable=false,message="attachment has no PIM creation provenance",details={code="attachment_mismatch"}}) end
    end
    if not row then
        local service, serr = component.get_service()
        if serr then return nil, nil, serr end
        if not service then return nil, nil, errors.new({ kind = errors.UNAVAILABLE, message = "component service unavailable", details = { code = "contract_unavailable" } }) end
        if expected_id ~= id then
            return nil,nil,errors.new({kind=errors.CONFLICT,retryable=false,message="attachment differs from the activation intent",
                details={code="attachment_mismatch"}})
        end
        local token, perr = database.with_tx("prepare attachment provenance", function(tx)
            return creation_repo.prepare(tx, catalog_id, id :: string, request, uuid.v4() :: string)
        end)
        if perr or not token then return nil,nil,perr end
        local registered = registration.register_root_attachment({component_id=id,impl_id=kind,
            private_context={pim_creation=token,catalog_id=catalog_id,pim_plugin=plugin_id,generation=generation,config=config},
            meta={title=title or "Plugin"}},catalog_id,plugin_id)
        local eerr = envelope.error_of(registered :: component_types.ServiceEnvelope?, "register")
        if eerr then return nil, nil, eerr end
    end
    local _, confirm_err = database.with_tx("confirm attachment provenance", function(tx)
        return creation_repo.confirm(tx, id)
    end)
    if confirm_err then return nil, nil, confirm_err end
    if row and (row.meta or {}).owner~=catalog_id then
        local _,merr=component.set_meta(id,{owner=catalog_id})
        if merr then return nil,nil,merr end
    end
    if row and not values.equal((row.private_context or {}).config,config) then
        local _,cerr=component.update(id,{{type="PATCH_CONTEXT",payload={patch={config=config}}}})
        if cerr then return nil,nil,cerr end
    end
    return id, row == nil, nil
end

-- The component teardown hook is required to clear plugin-owned data.
local function cleanup_binding(binding: string): error?
    local entries, err = registry.find({ [".id"] = binding, [".kind"] = "contract.binding" })
    if err then return err end
    local entry = entries and entries[1]
    local data = entry and entry.data
    if type(data) == "table" then
        local contracts = (data :: types.JsonObject).contracts
        if type(contracts) == "table" then
            for _, declared in ipairs(contracts :: { types.JsonObject }) do
                if declared.contract == "kickside.contract:deletable" then return nil end
            end
        end
    end
    return errors.new({ kind = errors.UNAVAILABLE, retryable = true,
        message = "Restore the package that provides the attachment deletion binding before deactivating this plugin.",
        details = { code = "plugin_cleanup_unavailable", binding = binding } })
end

-- Read the exact attachment before deactivation or teardown. Once its binding
-- is gone the component platform cannot distinguish it from a kind with no hook.
function M.check_cleanup(id: string): error?
    local rows, lookup_err = component.list_system({ component_ids = { id }, limit = 1 })
    if lookup_err then return lookup_err end
    local row = rows and rows[1]
    if row then return cleanup_binding(row.impl_id) end
    return nil
end

-- remove requests platform deletion once; completion belongs to the component lifecycle.
function M.remove(id: string): error?
    local cleanup_err = M.check_cleanup(id)
    if cleanup_err then return cleanup_err end
    local service,serr=component.get_service()
    if serr or not service then return serr end
    local result,err=service:delete({component_id=id})
    if err then return err :: error end
    local eerr=envelope.error_of(result :: component_types.ServiceEnvelope?,"delete")
    if eerr then return eerr end
    local _, forget_err = database.with_tx("retire attachment provenance", function(tx)
        return creation_repo.forget(tx, id)
    end)
    return forget_err
end
return M
