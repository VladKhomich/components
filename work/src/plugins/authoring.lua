-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry = require("registry")
local guards = require("guards")
local types = require("types")
local work = require("work")
local ui_app = require("ui_app")
local M = {}

local MAX_CHOICES = 200
local function limit_error(kind: string): error
    return errors.new({ kind = errors.UNAVAILABLE, message = "Work Admin discovery exceeds the installed " .. kind .. " limit",
        details = { code = "options_limit", type = kind, limit = MAX_CHOICES } })
end

-- Fixed selectors use the runtime's revision-aware finder cache. Its Lua
-- registry API applies the caller's registry.get access on every lookup.
local function entries(kind: string, name: string): ({ registry.Entry }?, error?)
    local found, err = registry.find({ [".kind"] = kind, ["meta.type"] = "kickside.work." .. name })
    if err then return nil, err end
    if #found > MAX_CHOICES then return nil, limit_error(name) end
    return found, nil
end

local function ordered(a: types.Label, b: types.Label): boolean
    if a.title == b.title then return a.id < b.id end
    return a.title < b.title
end

local function nonblank(value: unknown): boolean
    return type(value) == "string" and value:match("%S") ~= nil
end

local function rule(entry: registry.Entry, owner: string): work.AuthoringChoice
    local meta = entry.meta or {}
    local name = entry.id:match("([^:]+)$") or entry.id
    local title = nonblank(meta.title) and meta.title :: string or name:gsub("[_%.%-]+", " "):gsub("^%l", string.upper)
    local reads: { string } = table.create(1, 0)
    for index = 1, type(meta.reads) == "table" and math.min(#meta.reads, MAX_CHOICES) or 0 do
        local field = (meta.reads :: { unknown })[index]
        if type(field) == "string" then reads[#reads + 1] = field end
    end
    return { id = entry.id, title = title, plugin = owner, reads = reads,
        description = type(meta.description) == "string" and meta.description or nil }
end

function M.list(plugins: { [string]: work.Plugin }): (types.Choices?, error?)
    local out: types.Choices = { guards = table.create(1, 0), scopes = table.create(1, 0), ui_apps = table.create(1, 0) }
    for _, plugin in pairs(plugins) do
        for _, guard in ipairs(plugin.guards) do
            local client, err = guards.open(guard.id)
            if client then out.guards[#out.guards + 1] = guard
            elseif err and (err:details() or {}).code ~= "guard_unavailable" then return nil, err end
        end
    end
    if #out.guards > MAX_CHOICES then return nil, limit_error("guard") end
    table.sort(out.guards, ordered)
    local scopes, serr = entries("registry.entry", "scope")
    if serr then return nil, serr end
    for _, entry in ipairs(scopes or {}) do
        local owner = (entry.meta or {}).plugin
        local plugin = type(owner) == "string" and plugins[owner]
        if plugin then
            for _, seam in ipairs(plugin.seams) do
                if seam == entry.id then out.scopes[#out.scopes + 1] = rule(entry, owner :: string); break end
            end
        end
    end
    table.sort(out.scopes, ordered)
    local apps, err = entries("registry.entry", "ui.app")
    if err then return nil, err end
    for _, entry in ipairs(apps or {}) do
        if ui_app.valid_entry(entry) then
            out.ui_apps[#out.ui_apps + 1] = { id = entry.id, title = (entry.meta or {}).title :: string }
        end
    end
    table.sort(out.ui_apps, ordered)
    return out, nil
end

return M
