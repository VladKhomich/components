-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local scope = require("scope")
local work = require("work")

local function match(request: work.ScopeRequest): (work.ScopeResult?, error?)
    local minutes = request.params.minutes and request.params.minutes.gt
    local over = request.params.over_estimate and request.params.over_estimate.eq
    if (minutes ~= nil and (type(minutes) ~= "number" or math.tointeger(minutes) == nil))
        or (over ~= nil and (type(over) ~= "number" or math.tointeger(over) == nil))
        or request.limit < 1 or request.limit > 200 then
        return nil, errors.new({ kind = errors.INVALID, message = "Invalid logged time filters or page size", details = { code = "invalid_query" } })
    end
    return scope.match(request, minutes :: integer?, over :: integer?)
end

return { match = match }
