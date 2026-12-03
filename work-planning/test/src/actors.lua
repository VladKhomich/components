-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local execution_identity = require("execution_identity")
local security = require("security")
local uuid = require("uuid")

local M = {}
local MEMBERS = "kickside.security.groups:members"
local ADMIN = "app.security:work_admin"
local SOURCE = "work-planning-harness"

local function provisioning()
    return assert(assert(contract.get("kickside.users:user_provisioning")):open())
end

local function provision(groups: { string }): security.Actor
    local users = provisioning()
    local created = assert(users:create_passwordless_user({
        email = uuid.v4() .. "@work.test", full_name = "Work test user",
    }))
    assert(created.ok, tostring(created.error))
    local id = assert(created.user_id)
    local completed = assert(users:complete_passwordless_user({
        identifier = id, source = SOURCE, group_ids = groups,
    }))
    assert(completed.ok, tostring(completed.error))
    return assert(security.new_actor(id, { user_id = id, status = "active", security_groups = groups }))
end

function M.member(extra_group: string?): security.Actor
    local groups = { MEMBERS }
    if extra_group then groups[#groups + 1] = extra_group end
    return provision(groups)
end

function M.admin(extra_group: string?): security.Actor
    local groups = { MEMBERS, ADMIN }
    if extra_group then groups[#groups + 1] = extra_group end
    return provision(groups)
end

function M.outsider(): security.Actor
    return provision({})
end

local function resolve(actor: security.Actor)
    local definition = assert(contract.get("kickside.contract:scope_resolver"))
    local caller = assert(definition:with_actor(actor))
    local scoped = assert(caller:with_scope(security.scope()))
    local resolver = assert(scoped:open())
    return resolver:resolve({ principal = { kind = "user", id = actor:id() } })
end

function M.scope(actor: security.Actor): security.Scope
    local resolved = assert(resolve(actor))
    return assert(execution_identity.scope_from_groups(resolved.scope_groups or {}, resolved.scope_policy_ids or {}))
end

return M
