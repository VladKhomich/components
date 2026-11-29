-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Saved views carry query and presentation data and evaluate under the viewer.
local component = require("component")
local child_registration = require("child_registration")
local security = require("security")
local funcs = require("funcs")
local consts = require("consts")
local identity = require("identity")
local component_envelope = require("component_envelope")
local component_types = require("component_types")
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

type Anchor = { board_id: string, personal: boolean }
type MutationResult = domain.ViewResult | domain.DeleteViewResult

function M.anchor(request: { view_id: string }): (Anchor?, error?)
    local rows, err = component.query({ component_ids = { request.view_id }, impl_ids = { KIND },
        access_mask = component.ACCESS.WRITE, include = { placement = true, meta = false }, limit = 1 })
    if err then return nil, err :: error end
    local row = rows and rows[1]
    if not row then return nil, denied() end
    if row.parent_id then return { board_id = row.parent_id, personal = false }, nil end
    local context, cerr = component.get_context(request.view_id, component.ACCESS.WRITE)
    if cerr then return nil, cerr :: error end
    if not context or type(context.board_id) ~= "string" then
        return nil, errors.new({ kind = errors.INTERNAL, message = "view board reference is missing", details = { code = "row_corrupt" } })
    end
    return { board_id = context.board_id :: string, personal = true }, nil
end

local function managed(view_id: string, mask: integer): error?
    local result, err = funcs.call("kickside.work.command:view_anchor", { view_id = view_id })
    if err then return err end
    local anchor = result :: Anchor
    if anchor.personal then
        local _, aerr = component.validate_access(view_id, mask)
        if not aerr then
            local _, owner, owner_err = component.list_access(view_id)
            local actor = security.actor()
            if not owner_err and actor and owner == actor:id() then return nil end
            aerr = owner_err
        end
        if aerr and not errors.is(aerr, errors.PERMISSION_DENIED) then return aerr :: error end
    end
    local _, aerr = component.validate_access(anchor.board_id, component.ACCESS.ADMIN)
    if aerr and errors.is(aerr, errors.PERMISSION_DENIED) then return denied() end
    return aerr :: error?
end

function M.rename(request: domain.RenameViewRequest): (domain.ViewResult?, error?)
    local err = managed(request.view_id, component.ACCESS.WRITE)
    if err then return nil, err end
    local result, write_err = funcs.call("kickside.work.command:view_mutation", request)
    return result :: domain.ViewResult?, write_err
end

function M.delete(request: { view_id: string }): (domain.DeleteViewResult?, error?)
    local err = managed(request.view_id, component.ACCESS.DELETE)
    if err then return nil, err end
    local result, delete_err = funcs.call("kickside.work.command:view_mutation", request)
    return result :: domain.DeleteViewResult?, delete_err
end

function M.mutate(request: { view_id: string, title: string? }): (MutationResult?, error?)
    if request.title then
        local updated, err = component.set_meta(request.view_id, { title = request.title })
        if not updated or err then return nil, err :: error? end
        return { view_id = request.view_id }, nil
    end
    local service, err = component.get_service()
    if err or not service then return nil, err :: error? end
    local result, call_err = service:delete({ component_id = request.view_id })
    if call_err then return nil, call_err :: error end
    local derr = component_envelope.error_of(result :: component_types.ServiceEnvelope, "delete")
    if derr then return nil, derr end
    return { view_id = request.view_id, deleted = result.deleted == true, in_progress = result.in_progress == true }, nil
end

function M.create(request: domain.CreateViewRequest, component_id: string?): (domain.ViewResult?, error?)
    local aerr = access.admit(request.board_id, request.personal and component.ACCESS.READ or component.ACCESS.WRITE)
    if aerr then return nil, aerr end
    local verr = views.validate(request.board_id, request.view)
    if verr then return nil, verr end
    local grants = { { subject_id = consts.EXECUTION_SERVICE, subject_type = "service",
        access_mask = component.ACCESS.WRITE | component.ACCESS.DELETE } }
    if request.personal then
        local actor, err = security.actor()
        if err or not actor then return nil, err or denied() end
        local owner, owner_err = identity.principal_of_key(actor:id())
        if owner_err or not owner then return nil, owner_err end
        grants[2] = { subject_id = owner.id, subject_type = owner.kind, access_mask = component.ACCESS.FULL }
    end
    local registration = { component_id = component_id, impl_id = KIND, parent_id = not request.personal and request.board_id or nil,
        additional_access = grants, private_context = { board_id = request.board_id, view = request.view },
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

-- install keeps one shared component identity for a pack's named view.
function M.install(component_id: string, request: domain.CreateViewRequest, revision: integer?): (domain.ViewResult?, error?)
    local rows, err = component.query({ component_ids = { component_id }, impl_ids = { KIND }, include = { meta = true }, limit = 1 })
    if err then return nil, err :: error end
    if not rows or #rows == 0 then return M.create(request, component_id) end
    local context, cerr = component.get_context(component_id, component.ACCESS.READ)
    if cerr then return nil, cerr :: error end
    if not context or (context :: domain.ViewContext).board_id ~= request.board_id then return nil, invalid("pack view identity belongs to its board", "idempotency_conflict") end
    if values.equal((context :: domain.ViewContext).view, request.view) and rows[1].meta and rows[1].meta.title == request.title then
        return { view_id = component_id }, nil
    end
    return M.save({ view_id = component_id, view = request.view, title = request.title }, revision)
end

function M.save(request: domain.SaveViewRequest, revision: integer?): (domain.ViewResult?, error?)
    local title: component_types.Command? = nil
    if request.title ~= nil then
        local terr = managed(request.view_id, component.ACCESS.WRITE)
        if terr then return nil, terr end
        title = { type = "SET_META", payload = { fields = { title = request.title } } }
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

return M
