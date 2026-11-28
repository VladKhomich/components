-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Harness users with persisted rows so deferred projections resolve their principals.
local contract = require("contract")
local security = require("security")

local M = {}

M.PLATFORM_MEMBERS = "kickside.security.groups:members"

local function persist(id: string, groups: { string }): security.Actor
    local provisioning = assert(assert(contract.get("kickside.users:user_provisioning")):open())
    local created = assert(provisioning:create_passwordless_user({ email = id .. "@pim.test", full_name = "PIM test user" }))
    assert(created.ok, tostring(created.error))
    local user_id = assert(created.user_id)
    local completed = assert(provisioning:complete_passwordless_user({
        identifier = user_id, source = "pim-harness", group_ids = groups,
    }))
    assert(completed.ok, tostring(completed.error))
    return security.new_actor(user_id, { user_id = user_id, status = "active", security_groups = groups })
end

-- member persists a user of the platform Members group, which carries no
-- permissive harness policy.
function M.member(id: string): security.Actor
    return persist(id, { M.PLATFORM_MEMBERS })
end

-- outsider persists a user of no group.
function M.outsider(id: string): security.Actor
    return persist(id, {})
end

function M.admin(id: string): security.Actor
    return persist(id, { M.PLATFORM_MEMBERS, "app.security:pim_admin" })
end

return M
