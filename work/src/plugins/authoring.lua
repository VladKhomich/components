-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local guards = require("guards")
local scopes = require("scopes")
local search = require("search")
local types = require("types")
local work = require("work")
local ui_app = require("ui_app")
local M = {}

local MAX_CHOICES = 200
local function limit_error(kind: string): error
    return errors.new({ kind = errors.UNAVAILABLE, message = "Work Admin discovery exceeds the installed " .. kind .. " limit",
        details = { code = "options_limit", type = kind, limit = MAX_CHOICES } })
end

local function ordered(a: types.Label, b: types.Label): boolean
    if a.title == b.title then return a.id < b.id end
    return a.title < b.title
end

local function unopenable(err: error, unavailable_code: string): boolean
    local kind, code = err:kind(), (err:details() or {}).code
    return kind == errors.NOT_FOUND or kind == errors.PERMISSION_DENIED or code == unavailable_code or code == "plugin_not_admitted"
end

function M.list(plugins: { [string]: work.Plugin }): (types.Choices?, error?)
    local out: types.Choices = { guards = table.create(1, 0), scopes = table.create(1, 0), ui_apps = {} }
    for _, plugin in pairs(plugins) do
        for _, guard in ipairs(plugin.guards) do
            local client, err = guards.open(guard.id)
            if err and not unopenable(err, "guard_unavailable") then return nil, err end
            if client then out.guards[#out.guards + 1] = guard end
        end
    end
    if #out.guards > MAX_CHOICES then return nil, limit_error("guard") end
    table.sort(out.guards, ordered)
    local function add(choice: work.PluginSelection)
        out.scopes[#out.scopes + 1] = { id = choice.id, title = choice.title, plugin = choice.plugin,
            description = choice.description, reads = choice.reads, filters = choice.filters }
    end
    for _, plugin in pairs(plugins) do
        for _, choice in ipairs(plugin.scopes) do
            local client, err = scopes.open(choice.id)
            if err and not unopenable(err, "scope_unavailable") then return nil, err end
            if client then add(choice) end
        end
        for _, choice in ipairs(plugin.search_resolvers) do
            local client, err = search.open(choice.id)
            if err and not unopenable(err, "search_resolver_unavailable") then return nil, err end
            if client then add(choice) end
        end
    end
    if #out.scopes > MAX_CHOICES then return nil, limit_error("scope") end
    table.sort(out.scopes, ordered)
    local apps, err = ui_app.list(plugins)
    if err or not apps then return nil, err end
    out.ui_apps = apps
    return out, nil
end

return M
