-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local clock = require("clock")
local domain = require("domain")
local principals = require("principals")
local M = {}

function M.resolve_memberships(input: { principals: { string }, deadline: domain.Deadline? }): (domain.Memberships?, error?)
    local out: domain.Memberships = {}
    for _, key in ipairs(input.principals) do
        if input.deadline and clock.passed(input.deadline, time.now()) then
            return nil, errors.new({ kind = errors.TIMEOUT, message = "membership resolution deadline passed", details = { code = "membership_deadline" } })
        end
        local kind, id = key:match("^principal:([^:]+):(.+)$")
        local groups: { [string]: boolean } = {}
        if kind == "user" then
            local live, active, err = principals.groups_of(id :: string)
            if err then return nil, err end
            if active then for _, group in ipairs(live or {}) do groups[group] = true end end
        elseif kind == "group" then groups[id :: string] = true end
        out[key] = groups
    end
    return out, nil
end

return M
