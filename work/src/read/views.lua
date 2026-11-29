-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local access = require("access")
local component = require("component")
local catalog = require("catalog")
local contract = require("contract")
local component_types = require("component_types")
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
local KIND = "kickside.work.binding:view"

local function view_denied(): error
    return errors.new({ kind = errors.PERMISSION_DENIED, message = "view access denied", details = { code = "access_denied" } })
end

local function selection_error(view: domain.View): error?
    if not view.boards then return nil end
    local _, err = cross_board.selection(view.boards)
    if err and err:kind() == errors.PERMISSION_DENIED then return view_denied() end
    return err
end

function M.load(view_id: string, mask: integer): (domain.ViewContext?, error?)
    local rows, err = component.query({ component_ids = { view_id }, impl_ids = { KIND }, limit = 1 })
    if err then return nil, err :: error end
    if not rows or #rows ~= 1 then return nil, view_denied() end
    local context, cerr = component.get_context(view_id, mask)
    if cerr or not context then return nil, cerr :: error? end
    return context :: domain.ViewContext, nil
end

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

local function view_type(board_id: string, id: string, proposed: domain.Compiled?): (domain.JsonObject?, error?)
    local matches, err = registry.find({ [".kind"] = "registry.entry", ["meta.type"] = "kickside.work.ui.view", ["meta.id"] = id })
    if err then return nil, err end
    if matches and #matches > 0 then
        local installed, find_err = contract.find_implementations("kickside.work:plugin")
        if find_err then return nil, find_err end
        local plugin_namespaces = catalog.namespaces(installed or {})
        local host: domain.JsonObject? = nil
        for _, entry in ipairs(matches) do
            local namespace = entry.id:match("^([^:]+):")
            if namespace and not plugin_namespaces[namespace] then
                if host then return nil, nil end
                host = registry_values.canonical(entry.meta or {}) :: domain.JsonObject
            end
        end
        if host then return host, nil end
    end
    local compiled = proposed
    if not compiled then
        local snapshot, read_err = access.with_snapshot(board_id, nil, function(_tx: storage_types.Executor, board: domain.Board, _dialect: string): (domain.Compiled?, error?)
            return board.compiled, nil
        end)
        if read_err or not snapshot then return nil, read_err end
        compiled = snapshot
    end
    local found: domain.JsonObject? = nil
    for _, active in ipairs(compiled.plugins or {}) do
        local plugin, load_err = catalog.load(active.use)
        if load_err and load_err:kind() ~= errors.INVALID and (load_err:details() or {}).code ~= "plugin_not_admitted" then
            return nil, load_err
        end
        for _, placement in ipairs(plugin and plugin.placements or {}) do
            if type(placement) == "table" and placement.kind == "view" and placement.id == id then
                if found then return nil, nil end
                found = placement
            end
        end
    end
    return found, nil
end

function M.validate(board_id: string, view: domain.View, proposed: domain.Compiled?): error?
    local meta, merr = view_type(board_id, view.type, proposed)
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

function M.run(request: domain.RunViewRequest): (domain.QueryResult?, error?)
    local context, err = M.load(request.view_id, component.ACCESS.READ :: integer)
    if err or not context then return nil, err end
    local view = context.view
    local aerr = access.admit(context.board_id)
    if aerr then return nil, aerr end
    local meta, merr = view_type(context.board_id, view.type)
    if merr then return nil, merr end
    if not meta then
        local serr = selection_error(view)
        if serr then return nil, serr end
        return nil, errors.new({ kind = errors.UNAVAILABLE, message = "saved view type is unavailable",
            details = { code = "view_type_unavailable", view_type = view.type } })
    end
    if view.boards and request.min_seq ~= nil then
        return nil, failure.invalid("min_seq requires a single-board view", { code = "invalid_view" })
    end
    -- The top-level item cursor continues the flat page of a grouped view.
    local grouped = request.after == nil
    local result, qerr = cross_board.query({ group_by = grouped and view.group_by or nil, sub_group_by = grouped and view.sub_group_by or nil,
        board_id = context.board_id, where = view.where, order = view.order, scopes = view.scopes, boards = view.boards,
        limit = request.limit, after = request.after, cross_after = request.cross_after, group_after = request.group_after,
        group_limit = request.group_limit, measures = request.measures, min_seq = request.min_seq }, view.columns or {})
    if view.boards and qerr and qerr:kind() == errors.PERMISSION_DENIED then return nil, view_denied() end
    return result, qerr
end
-- get exposes presentation only after both component ACLs admit the caller.
function M.get(request: { view_id: string }): (domain.SavedView?, error?)
    local context, err = M.load(request.view_id, component.ACCESS.READ :: integer)
    if err or not context then return nil, err end
    local _, aerr = component.validate_access(context.board_id, component.ACCESS.READ)
    if aerr then return nil, aerr :: error end
    local selected_err = selection_error(context.view)
    if selected_err then return nil, selected_err end
    local rows, rerr = component.query({ component_ids = { request.view_id }, include = { meta = true }, limit = 1 })
    if rerr then return nil, rerr :: error end
    local row = rows and rows[1]
    if not row then return nil, view_denied() end
    local meta = row.meta or {}
    return { view_id = request.view_id, board_id = context.board_id, title = meta.title or "View", view = context.view }, nil
end

function M.list(request: domain.ListViewsRequest): (domain.ViewList?, error?)
    local _, aerr = component.validate_access(request.board_id, component.ACCESS.READ)
    if aerr then return nil, aerr :: error end
    local offset = request.after == nil and 0 or math.tointeger(tonumber(request.after))
    if not offset or offset < 0 then return nil, failure.invalid("after is a view-list cursor", { code = "invalid_view" }) end
    local limit = request.limit or 100
    local rows, err = component.query({ impl_ids = { KIND }, access_mask = component.ACCESS.READ :: integer,
        meta = { board_id = request.board_id }, include = { meta = false },
        order_by = { field = "created_at", direction = "ASC" }, offset = offset, limit = limit + 1 })
    if err or not rows then return nil, err :: error? end
    local ids: { string } = {}
    for i = 1, math.min(#rows, limit) do ids[i] = rows[i].component_id end
    local views: { domain.ViewListEntry } = {}
    if #ids == 0 then return { views = views }, nil end
    -- Component gates batch private-context reads separately. Hydrate only the admitted page.
    local page, perr = component.list_system({ component_ids = ids, impl_ids = { KIND },
        include = { meta = true, private_context = true }, limit = #ids })
    if perr or not page then return nil, perr :: error? end
    local by_id: { [string]: component_types.ComponentRow } = {}
    for _, row in ipairs(page) do by_id[row.component_id] = row end
    for _, id in ipairs(ids) do
        local row = by_id[id]
        if not row then return nil, access.changed() end
        local held = row.private_context :: domain.ViewContext?
        if not held or held.board_id ~= request.board_id then
            return nil, errors.new({ kind = errors.INTERNAL, message = "view board reference does not match its index", details = { code = "row_corrupt" } })
        end
        local selected_err = selection_error(held.view)
        if selected_err then
            if selected_err:kind() ~= errors.PERMISSION_DENIED and selected_err:kind() ~= errors.INVALID then return nil, selected_err end
            views[#views + 1] = { view_id = id, board_id = held.board_id, status = "unavailable" }
        else
            local meta = row.meta or {}
            views[#views + 1] = { view_id = id, board_id = held.board_id, title = meta.title or "View", view = held.view }
        end
    end
    return { views = views, after = #rows > limit and tostring(offset + limit) or nil }, nil
end
return M
