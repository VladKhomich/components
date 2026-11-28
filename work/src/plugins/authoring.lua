-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry = require("registry")
local types = require("types")
local ui_app = require("ui_app")
local M = {}

local MAX_CHOICES = 200
type IdSet = { [string]: boolean }
type Choices = { guards: { types.AuthoringChoice }, scopes: { types.AuthoringChoice }, ui_apps: { types.UIAppOption } }
type Label = { id: string, title: string }
type RuleKind = { kind: string, name: string, target: { types.AuthoringChoice } }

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

local function ordered(a: Label, b: Label): boolean
    if a.title == b.title then return a.id < b.id end
    return a.title < b.title
end

local function nonblank(value: unknown): boolean
    return type(value) == "string" and value:match("%S") ~= nil
end

local function rule(entry: registry.Entry, owner: string, kind: string): types.AuthoringChoice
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

function M.list(seams: { [string]: IdSet }): (Choices?, error?)
    local out: Choices = { guards = table.create(1, 0), scopes = table.create(1, 0), ui_apps = table.create(1, 0) }
    local rules: { RuleKind } = {
        { kind = "function.lua", name = "guard", target = out.guards },
        { kind = "registry.entry", name = "scope", target = out.scopes },
    }
    for _, spec in ipairs(rules) do
        local found, err = entries(spec.kind, spec.name)
        if err then return nil, err end
        for _, entry in ipairs(found or {}) do
            local owner = (entry.meta or {}).plugin
            if type(owner) == "string" and seams[owner] and seams[owner][entry.id] then
                spec.target[#spec.target + 1] = rule(entry, owner, spec.name)
            end
        end
        table.sort(spec.target, ordered)
    end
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
