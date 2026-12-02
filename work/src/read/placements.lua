-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local operands = require("operands")
local rules = require("rules")
local predicates = require("predicates")
local catalog = require("catalog")
local plugin_rules = require("plugin_rules")
local scopes = require("scopes")
local search = require("search")
local domain = require("domain")

local M = {}
local LIMIT_PER_SLOT = 16
local MAX_TEXT_BYTES = 255

local function text(raw: unknown): string?
    if type(raw) ~= "string" or #raw > MAX_TEXT_BYTES or not raw:match("%S") or raw:find("%z") then return nil end
    return raw
end

local function placement(raw: unknown, plugin: string, grants: domain.BoardAccess, board: domain.Board): domain.ConsumerPlacement?
    if type(raw) ~= "table" then return nil end
    local meta = raw :: domain.JsonObject
    local kind = meta.kind
    if kind ~= "card" and kind ~= "panel" and kind ~= "filter" then return nil end
    local id, title = text(meta.id), text(meta.title)
    local access = meta.access == nil and "read" or text(meta.access)
    if not id or not title or not access or not grants[access]
        or id:match("^([^:%s]+):[^:%s]+$") ~= plugin:match("^([^:]+):") then return nil end
    local order = meta.order == nil and 100 or math.tointeger(tonumber(meta.order))
    if not order or order < -2147483647 or order > 2147483647 then return nil end
    local tag = text(meta.tag)
    if meta.tag ~= nil and (not tag or not tag:match("^[a-z][a-z0-9._]*%-[a-z0-9._%-]*$")) then return nil end
    if kind ~= "filter" and not tag then return nil end
    local target = text(meta.target)
    if meta.target ~= nil and not target then return nil end
    local slot = kind
    if kind == "filter" then
        if not target then return nil end
    elseif kind == "panel" and target and target:match("^board:[a-z][a-z0-9_%-]*$") then
        slot = "board_panel"
    else
        if target and target ~= "item" then return nil end
        slot = kind == "card" and "card_badge" or "drawer_panel"
        target = "item"
        if meta.type_ref ~= nil then
            local item_type = text(meta.type_ref)
            if not item_type or not board.model.item_types[item_type] then return nil end
            target = target .. ":" .. item_type
        end
    end
    local summary: domain.PlacementSummary? = nil
    if kind == "card" and type(meta.summary) == "table" then
        local method, path = meta.summary.method, text(meta.summary.path)
        if (method == "GET" or method == "POST") and path and plugin_rules.local_path(path) then
            summary = { method = method, path = path }
        end
    end
    return { id = id, slot = slot, tag = tag, title = title, order = order, access = access, plugin = plugin, target = target, summary = summary }
end

local function binding_admitted(client: unknown, err: error?): (boolean, error?)
    if not err then return client ~= nil, nil end
    local kind = err:kind()
    if kind == errors.NOT_FOUND or kind == errors.PERMISSION_DENIED then return false, nil end
    return false, err
end

local function filter_admitted(target: string, board: domain.Board, grants: domain.BoardAccess,
    active: { domain.Plugin }, resolve: domain.Resolver): (boolean, error?)
    local kind, id = target:match("^([a-z]+):(.+)$")
    if not id then return false, nil end
    if kind == "field" then return resolve(id) ~= nil, nil end
    if kind == "operand" then
        if not catalog.owns(active, id, "operands") then return false, nil end
        return binding_admitted(operands.open(id))
    end
    if kind ~= "scope" then return false, nil end
    local _, scope = catalog.owns(active, id, "scopes")
    if scope then
        if grants[scope.access] ~= true then return false, nil end
        return binding_admitted(scopes.open(id))
    end
    local _, lexical = catalog.owns(active, id, "search_resolvers")
    if lexical and grants[lexical.access] then
        for _, adopted in ipairs(board.compiled.scopes or {}) do
            if adopted == id then return search.validate_scope(board.compiled, lexical) == nil, nil end
        end
    end
    return false, nil
end

function M.list(board: domain.Board, grants: domain.BoardAccess, selected: { domain.PluginView },
    admitted: { [string]: domain.Plugin }): ({ domain.ConsumerPlacement }?, error?)
    local out: { domain.ConsumerPlacement } = table.create(1, 0)
    local active: { domain.Plugin } = {}
    local candidates: { domain.ConsumerPlacement } = {}
    for _, view in ipairs(selected) do
        local plugin = admitted[view.plugin]
        if plugin and view.active and view.config and view.lifecycle.state ~= "failed" then
            active[#active + 1] = plugin
            for _, declaration in ipairs(plugin.placements) do
                local item = placement(declaration, plugin.id, grants, board)
                if item then candidates[#candidates + 1] = item end
            end
        end
    end
    if #candidates == 0 then return out, nil end
    table.sort(candidates, function(a: domain.ConsumerPlacement, b: domain.ConsumerPlacement): boolean
        if a.order ~= b.order then return a.order < b.order end
        if a.id ~= b.id then return a.id < b.id end
        return a.plugin < b.plugin
    end)
    local counts: { [string]: integer } = {}
    local seen: { [string]: boolean } = {}
    local panels: { [string]: boolean } = {}
    local filters: { [string]: boolean } = {}
    local resolve = rules.resolver(board, predicates.targets(board.compiled, nil, {}))
    for _, item in ipairs(candidates) do
        local count = counts[item.slot] or 0
        if count < LIMIT_PER_SLOT and not seen[item.id] then
            local admitted = true
            if item.slot == "board_panel" then
                admitted = not panels[item.target]
                panels[item.target] = true
            elseif item.slot == "filter" then
                if filters[item.target] == nil then
                    local visible, err = filter_admitted(item.target, board, grants, active, resolve)
                    if err then return nil, err end
                    filters[item.target] = visible
                end
                admitted = filters[item.target]
            end
            if admitted then
                out[#out + 1], counts[item.slot], seen[item.id] = item, count + 1, true
            end
        end
    end
    return out, nil
end

return M
