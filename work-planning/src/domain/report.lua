-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")
local work = require("work")
local M = {}

function M.bucket(): types.Bucket
    return { load = 0, missing_estimates = 0, items = 0 }
end

function M.add(target: types.Bucket, amount: number?)
    target.items = target.items + 1
    if amount ~= nil then
        target.load = target.load + amount
    else
        target.missing_estimates = target.missing_estimates + 1
    end
end

function M.assignee(value: unknown): string?
    if type(value) ~= "table" then return nil end
    local principal = value :: work.PrincipalDecl
    return principal.kind == "user" and principal.id or nil
end

function M.person(people: { [string]: types.Person }, id: string): types.Person
    local held = people[id]
    if held then return held end
    local row: types.Person = { person = id, load = 0, missing_estimates = 0, items = 0 }
    people[id] = row
    return row
end

function M.amount(item: work.ItemView, original: string?, remaining: string?): number?
    local values = item.values
    -- Work distinguishes suppressed fields from absent and cleared values.
    -- A suppressed remaining estimate must not be interpreted as unset.
    if remaining and item.value_states[remaining] == nil then return nil end
    return tonumber(remaining and values[remaining]) or tonumber(original and values[original])
end

return M
