-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Saved views carry query and presentation data and evaluate under the viewer.
local component = require("component")
local child_registration = require("child_registration")
local security = require("security")
local component_envelope = require("component_envelope")
local component_types = require("component_types")
local requests = require("requests")
local access = require("access")
local domain = require("domain")
local values = require("values")
local views = require("views")
local M = {}
local KIND = "kickside.work.binding:view"
local function invalid(message: string, code: string?): error
    return errors.new({ kind = errors.INVALID, message = message, details = { code = code or "invalid_view" } })
end
local function denied(): error
    return errors.new({ kind = errors.PERMISSION_DENIED, message = "view owner or board ADMIN required", details = { code = "access_denied" } })
end

-- The owning service checks authority before exposing or mutating private view state.
local function managed(view_id: string): (domain.ViewContext?, error?)
    local rows, err = component.list_system({ component_ids = { view_id }, impl_ids = { KIND },
        include = { meta = true, private_context = true }, limit = 1 })
    if err then return nil, err :: error end
    if not rows or #rows ~= 1 then return nil, denied() end
    local row = rows[1]
    local context = row.private_context :: domain.ViewContext
    if not context or type(context.board_id) ~= "string" then
        return nil, errors.new({ kind = errors.INTERNAL, message = "view board reference is missing", details = { code = "row_corrupt" } })
    end
    local actor = security.actor()
    if actor and row.meta and row.meta.owner == actor:id() then return context, nil end
    local _, aerr = component.validate_access(context.board_id, component.ACCESS.ADMIN)
    if aerr then
        if aerr:kind() == errors.PERMISSION_DENIED then return nil, denied() end
        return nil, aerr :: error
    end
    return context, nil
end

local function title_command(view_id: string, title: string): ({ type: string, payload: { fields: { [string]: string } } }?, error?)
    local context, err = managed(view_id)
    if err or not context then return nil, err end
    return { type = "SET_META", payload = { fields = { title = title } } }, nil
end

function M.rename(input: unknown): (domain.ViewResult?, error?)
    local perr = requests.parse("rename", input, "kickside.work:view")
    if perr then return nil, perr end
    local request = input :: domain.RenameViewRequest
    local change, err = title_command(request.view_id, request.title)
    if err or not change then return nil, err end
    local updated, uerr = component.set_meta(request.view_id, change.payload.fields, { trusted_runtime = true })
    if uerr or not updated then return nil, uerr :: error? end
    return { view_id = request.view_id }, nil
end

function M.delete(input: unknown): (domain.DeleteViewResult?, error?)
    local perr = requests.parse("delete", input, "kickside.work:view")
    if perr then return nil, perr end
    local request = input :: { view_id: string }
    local context, err = managed(request.view_id)
    if err or not context then return nil, err end
    local deleted, derr = component.system_delete(request.view_id)
    if derr then
        if derr:kind() == errors.CONFLICT and (derr:details() or {}).cleanup_pending == true then
            return { view_id = request.view_id, deleted = false, in_progress = true }, nil
        end
        return nil, derr :: error
    end
    return { view_id = request.view_id, deleted = deleted, in_progress = false }, nil
end

local function create(request: domain.CreateViewRequest, component_id: string?): (domain.ViewResult?, error?)
    local aerr = access.admit(request.board_id, request.personal and component.ACCESS.READ or component.ACCESS.WRITE)
    if aerr then return nil, aerr end
    local verr = views.validate(request.board_id, request.view)
    if verr then return nil, verr end
    local registration = { component_id = component_id, impl_id = KIND, parent_id = not request.personal and request.board_id or nil,
        private_context = { board_id = request.board_id, view = request.view },
        meta = { title = request.title or "View", board_id = request.board_id } }
    local out, err
    if request.personal then
        local service, serr = component.get_service()
        if serr or not service then return nil, serr :: error? end
        out, err = service:register(registration)
    else
        out = child_registration.register_owned_child(registration)
    end
    if err then return nil, err :: error end
    local eerr = component_envelope.error_of(out :: component_types.ServiceEnvelope, "register")
    if eerr then return nil, eerr end
    return { view_id = out.component_id :: string }, nil
end

function M.create(input: unknown): (domain.ViewResult?, error?)
    local perr = requests.parse("create", input, "kickside.work:view")
    if perr then return nil, perr end
    return create(input :: domain.CreateViewRequest, nil)
end

-- install keeps one shared component identity for a pack's named view.
function M.install(component_id: string, request: domain.CreateViewRequest, revision: integer?): (domain.ViewResult?, error?)
    local rows, err = component.query({ component_ids = { component_id }, impl_ids = { KIND }, include = { meta = true }, limit = 1 })
    if err then return nil, err :: error end
    if not rows or #rows == 0 then return create(request, component_id) end
    local context, cerr = component.get_context(component_id, component.ACCESS.READ)
    if cerr then return nil, cerr :: error end
    if not context or (context :: domain.ViewContext).board_id ~= request.board_id then return nil, invalid("pack view identity belongs to its board", "idempotency_conflict") end
    if values.equal((context :: domain.ViewContext).view, request.view) and rows[1].meta and rows[1].meta.title == request.title then
        return { view_id = component_id }, nil
    end
    return M.save({ view_id = component_id, view = request.view, title = request.title }, revision)
end

function M.save(input: unknown, revision: integer?): (domain.ViewResult?, error?)
    local perr = requests.parse("save", input, "kickside.work:view")
    if perr then return nil, perr end
    local request = input :: domain.SaveViewRequest
    local title: component_types.Command? = nil
    if request.title ~= nil then
        local terr: error?
        title, terr = title_command(request.view_id, request.title)
        if terr then return nil, terr end
    end
    local context, err = views.load(request.view_id, component.ACCESS.WRITE :: integer)
    if err or not context then return nil, err end
    if request.view.boards then
        local aerr = access.admit(context.board_id)
        if aerr then return nil, aerr end
    end
    local verr = views.validate(context.board_id, request.view)
    if verr then return nil, verr end
    local commands: { component_types.Command } = { { type = "PATCH_CONTEXT", payload = { patch = { view = request.view } } } }
    if title then commands[#commands + 1] = title end
    local updated, uerr = component.update(request.view_id, commands, { expected_revision = revision })
    if uerr or not updated then return nil, uerr :: error? end
    return { view_id = request.view_id }, nil
end

function M.run(input: unknown): (domain.QueryResult?, error?)
    local perr = requests.parse("run", input, "kickside.work:view")
    if perr then return nil, perr end
    return views.run(input :: domain.RunViewRequest)
end

function M.get(input: unknown): (domain.SavedView?, error?)
    local perr = requests.parse("get", input, "kickside.work:view")
    if perr then return nil, perr end
    return views.get(input :: { view_id: string })
end

function M.list(input: unknown): (domain.ViewList?, error?)
    local perr = requests.parse("list", input, "kickside.work:view")
    if perr then return nil, perr end
    return views.list(input :: domain.ListViewsRequest)
end
return M
