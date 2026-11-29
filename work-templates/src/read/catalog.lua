-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board = require("board")
local db = require("db")
local repo = require("repo")
local types = require("types")
local work = require("work")

local function fields(schema: work.SchemaView): { [string]: work.Field }
    local out: { [string]: work.Field } = {}
    for _, field in ipairs((schema.compiled :: work.Compiled).fields) do out[field.code] = field end
    return out
end

local function visible(client: work.BoardClient, board_id: string, id: string, live: boolean?): (boolean, error?)
    local item, err = client:get({ board_id = board_id, item = { id = id } })
    if err and err:kind() ~= errors.NOT_FOUND and err:kind() ~= errors.PERMISSION_DENIED then return false, err end
    return item ~= nil and (not live or item.item.life == "live"), nil
end

local function list(input: types.BoardRequest): (types.List?, error?)
    local client, err = board.board()
    if err or not client then return nil, err end
    local schema, schema_err = client:get_schema(input)
    if schema_err or not schema then return nil, schema_err end
    local eligible: string?
    for _, plugin in ipairs(schema.plugins or {}) do
        if plugin.plugin == "kickside.work.templates:plugin" and plugin.active then
            eligible = plugin.attachment_id
            break
        end
    end
    local records, read_err = db.with_db(function(handle): ({ types.Record }?, error?)
        local attachment, aerr = repo.attachment(handle, input.board_id)
        if aerr then return nil, aerr end
        if not attachment or attachment ~= eligible then
            return nil, errors.new({ kind = errors.NOT_FOUND, message = "Work Templates is inactive on this board",
                details = { code = "plugin_inactive" } })
        end
        return repo.active(handle, attachment)
    end)
    if read_err or not records then return nil, read_err end
    local live = fields(schema)
    local history = { [schema.generation] = live }
    local admission: { [string]: boolean } = {}
    local references: { [string]: { [string]: boolean } } = {}
    local function allowed(code: string, prior: work.Field?): (boolean, error?)
        local current = live[code]
        if not prior or not current or prior.id ~= current.id or prior.type ~= current.type or prior.form ~= current.form
            or prior.cardinality ~= current.cardinality or prior.plugin ~= current.plugin then return false, nil end
        if not current.access or current.access.read == nil then return true, nil end
        if admission[code] == nil then
            local result, err = client:explain({ board_id = input.board_id, where = { field = code, op = "is_null", value = true } })
            local reason = err and (err:details() or {}).code
            -- Work resolves the field's read rule before looking for its index.
            if err and reason ~= "field_denied" and reason ~= "field_unindexed" then return false, err end
            admission[code] = result ~= nil or reason == "field_unindexed"
        end
        return admission[code], nil
    end
    local function redact(value: unknown): (unknown, error?)
        local target = type(value) == "table" and value :: types.Map or {}
        if type(target.board) ~= "string" or type(target.item) ~= "string" then return { unavailable = true }, nil end
        local known = references[target.board] or {}
        references[target.board] = known
        if known[target.item] == nil then
            local ok, err = visible(client, target.board, target.item)
            if err then return nil, err end
            known[target.item] = ok
        end
        return known[target.item] and value or { unavailable = true }, nil
    end
    for _, raw in ipairs(records) do
        local record = raw :: types.Record
        local original = history[record.schema_generation]
        if not original then
            local past, err = client:get_schema({ board_id = input.board_id, generation = record.schema_generation })
            if err and (err:details() or {}).code ~= "generation_not_found" then return nil, err end
            original = past and fields(past) or {}
            history[record.schema_generation] = original
        end
        local preset = record.preset
        local defaults: types.Map = table.create(0, 1)
        for code, value in pairs(preset.values or {}) do
            local ok, terr = allowed(code, original[code])
            if terr then return nil, terr end
            if ok then
                local field = live[code]
                if field.type ~= "item" then defaults[code] = value
                elseif field.cardinality == "one" then
                    local item, rerr = redact(value)
                    if rerr then return nil, rerr end
                    defaults[code] = item
                elseif type(value) == "table" then
                    local items: { unknown } = {}
                    for _, member in ipairs(value :: { unknown }) do
                        local item, rerr = redact(member)
                        if rerr then return nil, rerr end
                        items[#items + 1] = item
                    end
                    defaults[code] = items
                end
            end
        end
        local overrides: { string } = {}
        for _, code in ipairs(record.override_fields) do
            local ok, oerr = allowed(code, original[code])
            if oerr then return nil, oerr end
            if ok then overrides[#overrides + 1] = code end
        end
        if preset.parent then
            local ok, perr = visible(client, input.board_id, preset.parent, true)
            if perr then return nil, perr end
            if not ok then preset.parent = nil end
        end
        preset.values, record.override_fields = defaults, overrides
    end
    if #records > 0 then
        local current, err = client:get_schema(input)
        if err or not current then return nil, err end
        if current.generation ~= schema.generation then
            return nil, errors.new({ kind = errors.CONFLICT, message = "Work schema changed during catalog read",
                details = { code = "generation_changed", generation = current.generation } })
        end
    end
    return { templates = records, generation = schema.generation, as_of = schema.as_of }, nil
end

return { list = list }
