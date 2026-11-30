-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local execution_identity = require("execution_identity")
local funcs = require("funcs")
local security = require("security")
local uuid = require("uuid")

local M = {}

M.MEMBERS = "kickside.security.groups:members"
M.ADMIN = "app.security:work_admin"
local SOURCE = "work-harness"

local function provisioning()
    return assert(assert(contract.get("kickside.users:user_provisioning")):open())
end

local function provision(groups: { string }): security.Actor
    local users = provisioning()
    local created = assert(users:create_passwordless_user({ email = uuid.v4() .. "@work.test",
        full_name = "Work test user" }))
    assert(created.ok, tostring(created.error))
    local id = assert(created.user_id)
    local completed = assert(users:complete_passwordless_user({ identifier = id, source = SOURCE, group_ids = groups }))
    assert(completed.ok, tostring(completed.error))
    return assert(security.new_actor(id, { user_id = id, status = "active", security_groups = groups }))
end

function M.user(admin: boolean?, extra_group: string?): security.Actor
    local groups = admin and { M.MEMBERS, M.ADMIN } or { M.MEMBERS }
    if extra_group then groups[#groups + 1] = extra_group end
    return provision(groups)
end

function M.outsider(): security.Actor
    return provision({})
end

function M.set_groups(id: string, groups: { string })
    local changed = assert(provisioning():apply_sourced_groups({ identifier = id, source = SOURCE, group_ids = groups }))
    assert(changed.ok, tostring(changed.error))
end

function M.scope(actor: security.Actor, extra_policy: string?): security.Scope
    if #actor:meta().security_groups == 0 then return assert(security.new_scope({})) end
    local definition = assert(contract.get("kickside.contract:scope_resolver"))
    local caller = assert(definition:with_actor(actor))
    local scoped = assert(caller:with_scope(security.scope()))
    local resolver = assert(scoped:open())
    local resolved = assert(resolver:resolve({ principal = { kind = "user", id = actor:id() } }))
    local scope = assert(execution_identity.scope_from_groups(resolved.scope_groups or {}, resolved.scope_policy_ids))
    if extra_policy then scope = scope:with(assert(security.policy(extra_policy))) end
    return scope
end

function M.executor(actor: security.Actor, scope: security.Scope): funcs.Executor
    local caller = assert(security.policy("app:caller_only"))
    return funcs.new():with_actor(actor):with_scope(scope:with(caller))
end

return M
