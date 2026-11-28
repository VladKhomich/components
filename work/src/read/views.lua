-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local access = require("access")
local cross_board = require("cross_board")
local domain = require("domain")
local failure = require("failure")
local predicates = require("predicates")
local query = require("query")
local registry = require("registry")
local registry_values = require("registry_values")
local schema = require("schema")
local shape = require("shape")
local storage_types = require("storage_types")

local M = {}

local function validate_fields(view: domain.View, model: domain.Model, requires: domain.ViewRequirements?): error?
    local resolve = predicates.targets(model.compiled)
    for _, field in ipairs(view.columns or {}) do
        if not model.fields[field] then
            local _, err = resolve(field)
            if err then return err end
        end
    end
    if requires and requires.group_by and view.group_by then
        local field = model.fields[view.group_by]
        local kind = field and field.type or view.group_by
        for _, value in ipairs(requires.group_by.kinds or {}) do if value == kind then return nil end end
        return failure.invalid("view type refuses this group_by kind", { code = "invalid_view" })
    end
    return nil
end

local function view_type(id: string): (domain.JsonObject?, error?)
    local matches, err = registry.find({ [".kind"] = "registry.entry", ["meta.type"] = "kickside.work.ui.view", ["meta.id"] = id })
    if err or not matches or #matches ~= 1 then return nil, err end
    return registry_values.canonical(matches[1].meta or {}) :: domain.JsonObject, nil
end

function M.validate(board_id: string, view: domain.View, proposed: domain.Compiled?): error?
    local meta, merr = view_type(view.type)
    if merr then return merr end
    if not meta then return failure.invalid("view type is unavailable", { code = "invalid_view" }) end
    local requires = meta.requires :: domain.ViewRequirements?
    if requires and requires.group_by and not view.group_by then return failure.invalid("view type requires group_by", { code = "invalid_view" }) end
    local config_schema = meta.config_schema
    if type(config_schema) ~= "table" then return failure.invalid("view type declares config_schema", { code = "invalid_view" }) end
    local cerr = shape.check(shape.tolerant(config_schema :: domain.JsonObject), view.config or {}, "view config")
    if cerr then return cerr end
    local request: domain.QueryRequest = { group_by = view.group_by, sub_group_by = view.sub_group_by, board_id = board_id,
        where = view.where, order = view.order, scopes = view.scopes, boards = view.boards }
    if view.boards then
        return cross_board.validate(request, view.columns or {})
    end
    if proposed then
        local model = schema.model(proposed)
        return query.validate_definition(request, proposed, model) or validate_fields(view, model, requires)
    end
    local _, err = query.explain(request)
    if err then return err end
    local _, verr = access.with_snapshot(board_id, nil, function(_tx: storage_types.Executor, board: domain.Board, _dialect: string): (domain.ReadStamp?, error?)
        local field_err = validate_fields(view, board.model, requires)
        if field_err then return nil, field_err end
        return {}, nil
    end)
    return verr
end

return M
