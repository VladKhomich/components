-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local failure = require("failure")
local shape = require("shape")
local types = require("types")

local M = {}
local SCOPE = "kickside.pim:scope"

function M.match(binding: types.ScopeBinding, request: types.ScopeMatchRequest): (types.ScopeMatchResult?, error?)
    local raw, err = binding:match(request)
    if err then return nil, failure.coded(err, "scope_match_failed") end
    local page = type(raw) == "table" and raw :: types.JsonObject or {}
    local length = shape.array_length(page.ids)
    local after = page.after
    local valid = length ~= nil and length <= request.limit
        and (after == nil or (type(after) == "string" and after ~= "" and length > 0))
    if valid then
        for _, id in ipairs(page.ids :: { unknown }) do
            if type(id) ~= "string" or id == "" then valid = false; break end
        end
    end
    if not valid then
        return nil, errors.new({ kind = errors.INTERNAL, message = "scope returned an invalid match page",
            details = { code = "scope_match_invalid" } })
    end
    return page :: types.ScopeMatchResult, nil
end

function M.candidates(id: string, request: types.ScopeMatchRequest, cap: integer): ({ string }?, error?)
    local definition, err = contract.get(SCOPE)
    if err then return nil, failure.coded(err, "contract_unavailable") end
    if not definition then return nil, errors.new({ kind = errors.UNAVAILABLE, message = "scope contract is unavailable",
        details = { code = "contract_unavailable" } }) end
    local binding, open_err = definition:open(id)
    if open_err then return nil, failure.coded(open_err, "contract_unavailable") end
    if not binding then return nil, errors.new({ kind = errors.UNAVAILABLE, message = "scope binding is unavailable",
        details = { code = "contract_unavailable", scope = id } }) end
    local client = binding :: types.ScopeBinding
    local ids: { string } = {}
    local continuations: { [string]: boolean } = {}
    repeat
        request.limit = math.min(request.limit, cap - #ids + 1)
        local page, match_err = M.match(client, request)
        if match_err or not page then return nil, match_err end
        for _, product_id in ipairs(page.ids) do ids[#ids + 1] = product_id end
        if #ids > cap then
            return nil, failure.invalid("scope matches more than " .. cap .. " products", { code = "scope_too_broad", scope = id })
        end
        local after = page.after
        if after then
            if continuations[after] then return nil, errors.new({ kind = errors.INTERNAL, message = "scope repeated a match continuation",
                details = { code = "scope_match_invalid", scope = id } }) end
            continuations[after] = true
        end
        request.after = after
    until request.after == nil
    return ids, nil
end

return M
