-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local close = require("close")
local json = require("json")
local schemas = require("schemas")
local types = require("types")
local work = require("work")

local function prepare(request: work.PrepareRequest): (work.PrepareResult?, error?)
    local valid, err = json.validate(schemas.plan_close.output, request.input)
    if err or not valid then
        return nil, errors.new({ kind = errors.INVALID, message = "Sprint close requires a Planning preview.",
            details = { code = "planning_snapshot_invalid" } })
    end
    return close.prepare(request, (request.input :: unknown) :: types.Preview)
end

return { prepare = prepare }
