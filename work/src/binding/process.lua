-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local requests = require("requests")
local commands = require("commands")
local types = require("types")
local M = {}

local function run(method: string, input: unknown): (types.ApplyResult?, error?)
    local err = requests.parse(method, input)
    if err then return nil, err end
    return commands.run(method, input :: { [string]: unknown })
end

function M.approve(input: unknown): (types.ApplyResult?, error?) return run("approve", input) end
function M.report(input: unknown): (types.ApplyResult?, error?) return run("report", input) end

return M
