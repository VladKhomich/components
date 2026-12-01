-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local catalog = require("catalog")
local failure = require("failure")
local types = require("types")

local M = {}

function M.validate_config(id: string, catalog_id: string, config: types.JsonObject): error?
    local binding, err = catalog.open(id)
    if err or not binding then return err end
    local _, verr = binding:validate_config({ catalog_id = catalog_id, config = config })
    if verr then return failure.coded(verr, "plugin_config_invalid") end
    return nil
end

function M.attached(id: string, catalog_id: string, attachment_id: string, intent: types.PluginIntent): error?
    local binding, err = catalog.open(id)
    if err or not binding then return err end
    local _, call_err = binding:attached({ catalog_id = catalog_id, attachment_id = attachment_id,
        generation = intent.generation, config = intent.config })
    return call_err and failure.coded(call_err, "plugin_attach_failed") or nil
end

function M.detached(id: string, catalog_id: string, attachment_id: string): error?
    local binding, err = catalog.open(id)
    if err then
        local code = (err:details() or {}).code
        if code == "unknown_plugin" or code == "plugin_not_admitted" then
            return errors.new({ kind = errors.UNAVAILABLE, retryable = true, cause = err,
                message = "Restore the plugin before detaching its attachment.",
                details = { code = "plugin_cleanup_unavailable", plugin = id } })
        end
        return err
    end
    if not binding then return failure.corrupt("plugin binding is missing") end
    local _, call_err = binding:detached({ catalog_id = catalog_id, attachment_id = attachment_id })
    return call_err and failure.coded(call_err, "plugin_detach_failed") or nil
end

return M
