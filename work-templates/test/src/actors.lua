-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Harness users with persisted rows so deferred projections resolve their principals.
local contract = require("contract")
local security = require("security")

local M = {}

M.MEMBER_GROUP = "app.security:work_test"
M.ADMIN_GROUP = "app.security:work_admin"
M.PLATFORM_MEMBERS = "kickside.security.groups:members"

local function persist(id: string, groups: { string }): security.Actor
    local provisioning = assert(assert(contract.get("kickside.users:user_provisioning")):open())
    local created = assert(provisioning:create_passwordless_user({ email = id .. "@work.test", full_name = "Work test user" }))
    assert(created.ok, tostring(created.error))
    local user_id = assert(created.user_id)
    local completed = assert(provisioning:complete_passwordless_user({
        identifier = user_id, source = "work-templates-harness", group_ids = groups,
    }))
    assert(completed.ok, tostring(completed.error))
    return security.new_actor(user_id, { user_id = user_id, status = "active", security_groups = groups })
end

-- make persists a harness user in the permissive member group and, unless member_only, in the
-- work administrator group the prefix registry grants WRITE to.
function M.make(id: string, member_only: boolean?): security.Actor
    local groups = { M.MEMBER_GROUP }
    if not member_only then groups[#groups + 1] = M.ADMIN_GROUP end
    return persist(id, groups)
end

-- real persists a user in the groups an installation assigns: the platform Members group and,
-- for a work administrator, the administration group. Neither carries a permissive harness policy.
function M.real(id: string, admin: boolean?): security.Actor
    local groups = { M.PLATFORM_MEMBERS }
    if admin then groups[#groups + 1] = M.ADMIN_GROUP end
    return persist(id, groups)
end

-- outsider persists a user that belongs to no group, so its scope holds no module policy.
function M.outsider(id: string): security.Actor
    return persist(id, {})
end

return M
