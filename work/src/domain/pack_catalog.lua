-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry_values = require("registry_values")
local shape = require("shape")
local domain = require("domain")
local declaration = require("declaration")
local json = require("json")
local VIEW_CREATE = shape.tolerant(assert(json.decode([==[{"type":"object","properties":{"board_id":{"type":"string","description":"Board component id returned by WorkListBoards; keys and titles do not resolve."},"view":{"type":"object","properties":{"type":{"type":"string","description":"Installed view type id, such as list or board; WorkGetView.view.type lists the selected type of an existing saved view."},"where":{"type":"object","description":"Filter tree: and/or/not, {field,op,value}, or {awaiting:true} for live items awaiting the caller. Principal member_of accepts a group id or list. Omit for all visible live items."},"order":{"anyOf":[{"type":"object","properties":{"field":{"type":"string","description":"Declared field code from WorkGetSchema; use the exact code rather than its display title."},"dir":{"type":"string","enum":["asc","desc"],"description":"Sort ascending or descending; omit for asc, with null values last."}},"required":["field"],"additionalProperties":false},{"type":"array","items":{"type":"object","properties":{"field":{"type":"string","description":"Declared field code from WorkGetSchema; use the exact code rather than its display title."},"dir":{"type":"string","enum":["asc","desc"],"description":"Sort ascending or descending; omit for asc, with null values last."}},"required":["field"],"additionalProperties":false},"minItems":1,"maxItems":3}],"description":"One indexed sort field or 1..3 {field,dir} entries on one board; cross-board queries accept one key, and omission sorts by rank."},"group_by":{"type":"string","description":"Field code from WorkGetSchema or a built-in grouping field; omit for an ungrouped view."},"sub_group_by":{"type":"string","description":"Second grouping field code from WorkGetSchema; omit for one grouping level and supply only with group_by."},"columns":{"type":"array","items":{"type":"string"},"description":"Field codes from WorkGetSchema to display; omit to use the presentation default."},"scopes":{"type":"array","items":{"type":"object","properties":{"id":{"type":"string","description":"Exact Work scope binding id from WorkGetSchema; use its declared filter schema for where."},"where":{"type":"object","description":"Filters accepted by this scope declaration from WorkGetSchema; omit to use the scope without additional filters."}},"required":["id"],"additionalProperties":false},"description":"Declared scope ids from WorkGetSchema, with optional filters; omit to apply no scope filters."},"card":{"type":"object","description":"Presentation metadata stored with the view; omit when no card layout is needed."},"config":{"type":"object","description":"Presentation configuration accepted by the installed view type declaration; WorkGetView shows the current config, and omission uses that type's defaults."},"boards":{"anyOf":[{"type":"string","enum":["readable"]},{"type":"array","items":{"type":"string"}}],"description":"Board component ids from WorkListBoards, or readable to select all readable boards; omit for a single-board query, with at most 50 boards."}},"required":["type"],"additionalProperties":false,"description":"Saved query and presentation definition; WorkGetView returns the existing definition for an update."},"title":{"type":"string","description":"Display title of the saved view; omit to use View."},"personal":{"type":"boolean","description":"Set true to create a private root view under board READ; omit or set false for a shared view under board WRITE."}},"required":["board_id","view"],"additionalProperties":false}]==])) :: domain.JsonObject)
local M = {}
local STRING: domain.JsonObject = { type = "string", minLength = 1 }
local function array(item: domain.JsonObject): domain.JsonObject return { type = "array", items = item } end
local function object(properties: domain.JsonObject, required: { string }): domain.JsonObject
    return { type = "object", properties = properties, required = required, additionalProperties = false }
end
local STATE = { type = "object", properties = { id = STRING, name = { type = "string" }, category = STRING }, required = { "id", "category" } }
local PROCESSES = shape.tolerant(array({ type = "object", properties = {
    id = STRING, initial = STRING, states = { type = "array", minItems = 1, items = STATE },
}, required = { "id", "initial", "states" } }))
local DATA = shape.tolerant(object({ additive = { type = "boolean" }, ui_app = STRING, schema = { type = "object" }, processes = array({ type = "object" }),
    views = array(object({ id = STRING, title = STRING, view = { type = "object" } }, { "id", "title", "view" })),
    automations = array(object({ id = STRING, type = STRING, input = { type = "object" } }, { "id", "type", "input" })),
    traits = array(STRING), requires = array(STRING), starter = object({ items = array({ type = "object" }), default = { type = "boolean" } }, { "items", "default" }),
}, { "schema", "views", "automations", "traits", "requires", "starter" }))
local function invalid(message: string): error
    return errors.new({ kind = errors.INVALID, message = message, details = { code = "invalid_pack" } })
end
local function processes_of(data: domain.PackData): { domain.ProcessDecl }?
    return data.processes or data.schema.processes
end

function M.declaration(data: domain.PackData): domain.Declaration
    local out = declaration.copy(data.schema)
    out.processes = declaration.copy(processes_of(data))
    out.policy = out.policy or {}
    out.scopes = out.scopes or {}
    out.plugins = out.plugins or {}
    local listed: { [string]: boolean } = {}
    for _, plugin in ipairs(out.plugins) do listed[plugin.use] = true end
    for _, id in ipairs(data.requires) do if not listed[id] then out.plugins[#out.plugins + 1] = { use = id } end end
    return out :: domain.Declaration
end

function M.validate(raw: unknown): (domain.PackData?, error?)
    local data = registry_values.canonical(raw)
    local err = shape.check(DATA, data, "pack data")
    if err then return nil, invalid(err:message()) end
    local data = data :: domain.PackData
    local effective = declaration.copy(data.schema)
    effective.processes = processes_of(data)
    local schema_err = declaration.check_shape(effective)
    if schema_err then
        if schema_err:kind() ~= errors.INVALID then return nil, schema_err end
        return nil, invalid(schema_err:message())
    end
    local processes = processes_of(data) or {}
    local process_err = shape.check(PROCESSES, processes, "pack processes")
    if process_err then return nil, invalid(process_err:message()) end
    local process_ids: { [string]: boolean } = {}
    for _, process in ipairs(processes) do
        if process_ids[process.id] then return nil, invalid("duplicate pack process id: " .. process.id) end
        process_ids[process.id] = true
    end
    for _, view in ipairs(data.views) do
        local view_err = shape.check(VIEW_CREATE, { board_id = "$board", title = view.title, view = view.view }, "create request")
        if view_err then
            if view_err:kind() ~= errors.INVALID then return nil, view_err end
            return nil, invalid("view " .. view.id .. ": " .. view_err:message())
        end
    end
    for _, section in ipairs({ data.views :: { { id: string } }, data.automations :: { { id: string } } }) do
        local seen: { [string]: boolean } = {}
        for _, item in ipairs(section) do
            if seen[item.id] then return nil, invalid("duplicate pack resource id: " .. item.id) end
            seen[item.id] = true
        end
    end
    local seen: { [string]: boolean } = {}
    for _, id in ipairs(data.requires) do
        if seen[id] or not id:match("^[^:]+:[^:]+$") then return nil, invalid("requires names unique exact plugin ids") end
        seen[id] = true
    end
    return data, nil
end

return M
