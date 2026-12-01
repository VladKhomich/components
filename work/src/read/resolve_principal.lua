-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local security = require("security")
local domain = require("domain")
local identity = require("identity")
local principals = require("principals")
local types = require("types")
local M = {}

function M.resolve_principal(input: unknown): (types.PrincipalResult?, error?)
    if type(input) ~= "table" or type((input :: { [string]: unknown }).groups) ~= "table" then return nil, principals.unavailable("holder groups are required") end
    local groups = (input :: { groups: { unknown } }).groups
    for _, id in ipairs(groups) do
        if type(id) ~= "string" or id == "" then return nil, principals.unavailable("holder group is malformed") end
        local exists, err = principals.group_exists(id)
        if err then return nil, err end
        if not exists then return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = false,
            message = "holder group " .. id .. " is absent", details = { code = "access_group_missing", group = id } }) end
    end
    if (input :: { validate_only: boolean? }).validate_only == true then return true, nil end
    local actor = security.actor()
    if not actor then return nil, principals.unavailable("caller principal is unavailable") end
    local principal, perr = identity.principal_of_key(actor:id())
    if perr then return nil, perr :: error end
    if not principal then return nil, principals.unavailable("caller principal cannot resolve") end
    local caller: domain.AccessCaller = { principal = principal :: domain.PrincipalDecl, groups = {}, admin = false }
    if principal.kind == "group" then caller.groups[principal.id] = true end
    if principal.kind == "user" then
        local groups, active, err = principals.groups_of(caller.principal.id)
        if err then return nil, err end
        if not active then return nil, principals.unavailable("caller has no active principal") end
        for _, group in ipairs(groups or {}) do caller.groups[group] = true end
    end
    return caller, nil
end

return M
