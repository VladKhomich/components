-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local execution_identity = require("execution_identity")
local security = require("security")
local uuid = require("uuid")

local M = {}
local MEMBERS = "kickside.security.groups:members"
local ADMIN = "app.security:work_admin"

function M.user(admin: boolean): (security.Actor, security.Scope)
    local groups = admin and { MEMBERS, ADMIN } or { MEMBERS }
    local users = assert(assert(contract.get("kickside.users:user_provisioning")):open())
    local created = assert(users:create_passwordless_user({ email = uuid.v4() .. "@work.test",
        full_name = "Work Search test user" }))
    assert(created.ok, tostring(created.error))
    local id = assert(created.user_id)
    local completed = assert(users:complete_passwordless_user({
        identifier = id, source = "work-search-harness", group_ids = groups,
    }))
    assert(completed.ok, tostring(completed.error))
    local actor = assert(security.new_actor(id, { user_id = id, status = "active", security_groups = groups }))
    local definition = assert(contract.get("kickside.contract:scope_resolver"))
    local scoped = assert(definition:with_actor(actor):with_scope(security.scope()))
    local resolver = assert(scoped:open())
    local resolved = assert(resolver:resolve({ principal = { kind = "user", id = id } }))
    local scope = assert(execution_identity.scope_from_groups(resolved.scope_groups or {}, resolved.scope_policy_ids or {}))
    return actor, scope
end

return M
