-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local catalog = require("catalog")
local rules = require("plugin_rules")
local registry = require("registry")
local types = require("types")
local M = {}

local function host_apps(installed: { string }, id: string?): ({ types.UIAppOption }?, error?)
    -- Kanban publishes a host app paired with its board pack.
    local selector = { [".kind"] = "registry.entry", ["meta.type"] = "kickside.work.ui.app", [".id"] = id }
    local entries, err = registry.find(selector)
    if err then return nil, err end
    local plugin_namespaces: { [string]: boolean } = {}
    for _, binding in ipairs(installed) do
        local namespace = binding:match("^([^:]+):")
        if namespace then plugin_namespaces[namespace] = true end
    end
    local apps: { types.UIAppOption } = table.create(1, 0)
    for _, entry in ipairs(entries or {}) do
        local meta = (entry.meta or {}) :: types.JsonObject
        local namespace = entry.id:match("^([^:]+):")
        if namespace and not plugin_namespaces[namespace] and meta.plugin == nil and type(meta.packs) == "table" and #meta.packs > 0 then
            local app = rules.ui_app(entry.id, meta)
            if app then apps[#apps + 1] = app end
        end
    end
    return apps :: { types.UIAppOption }, nil
end

function M.list(plugins: { [string]: types.Plugin }): ({ types.UIAppOption }?, error?)
    local installed, find_err = contract.find_implementations("kickside.work:plugin")
    if find_err then return nil, find_err end
    local apps, err = host_apps(installed or {})
    if err or not apps then return nil, err end
    for _, plugin in pairs(plugins) do
        for _, app in ipairs(plugin.ui_apps) do apps[#apps + 1] = app end
    end
    if #apps > 200 then
        return nil, errors.new({ kind = errors.UNAVAILABLE, message = "Work Admin discovery exceeds the installed UI app limit",
            details = { code = "options_limit", type = "ui.app", limit = 200 } })
    end
    table.sort(apps, function(a: types.UIAppOption, b: types.UIAppOption): boolean
        if a.title == b.title then return a.id < b.id end
        return a.title < b.title
    end)
    return apps :: { types.UIAppOption }, nil
end

function M.validate(id: string): error?
    local namespace = id:match("^([^:%s]+):[^:%s]+$")
    if namespace then
        local installed, find_err = contract.find_implementations("kickside.work:plugin")
        if find_err then return find_err end
        local apps, err = host_apps(installed or {}, id)
        if err then return err end
        if apps and #apps == 1 then return nil end
        for _, binding in ipairs(installed or {}) do
            if binding:match("^([^:]+):") == namespace then
                local plugin, load_err = catalog.load(binding, true)
                if load_err and load_err:kind() ~= errors.INVALID and (load_err:details() or {}).code ~= "plugin_not_admitted" then return load_err end
                for _, app in ipairs(plugin and plugin.ui_apps or {}) do if app.id == id then return nil end end
            end
        end
    end
    return errors.new({ kind = errors.INVALID, message = "board UI app is unavailable: " .. id,
        details = { code = "invalid_ui_app", ui_app = id } })
end

return M
