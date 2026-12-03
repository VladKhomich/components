-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local execution_identity = require("execution_identity")
local security = require("security")
local uuid = require("uuid")

local M = {}

local ADMIN = "app.security:work_admin"
local MEMBERS = "kickside.security.groups:members"

function M.user(admin: boolean?, full_name: string?, extra_group: string?): security.Actor
    local groups = admin and { MEMBERS, ADMIN } or { MEMBERS }
    if extra_group then groups[#groups + 1] = extra_group end
    local users = assert(assert(contract.get("kickside.users:user_provisioning")):open())
    local created = assert(users:create_passwordless_user({
        email = uuid.v4() .. "@work.test", full_name = full_name or "Work test user",
    }))
    assert(created.ok, tostring(created.error))
    local id = assert(created.user_id)
    local completed = assert(users:complete_passwordless_user({
        identifier = id, source = "work-time-harness", group_ids = groups,
    }))
    assert(completed.ok, tostring(completed.error))
    return assert(security.new_actor(id, { user_id = id, status = "active", security_groups = groups }))
end

function M.scope(actor: security.Actor): security.Scope
    local definition = assert(contract.get("kickside.contract:scope_resolver"))
    local acting = assert(definition:with_actor(actor))
    local scoped = assert(acting:with_scope(security.scope()))
    local resolver = assert(scoped:open())
    local resolved = assert(resolver:resolve({ principal = { kind = "user", id = actor:id() } }))
    return assert(execution_identity.scope_from_groups(resolved.scope_groups or {}, resolved.scope_policy_ids))
end

return M
