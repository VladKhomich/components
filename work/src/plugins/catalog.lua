-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")

local PLUGIN = "kickside.work:plugin"

local function run(request: { id: string? }): (unknown, error?)
    if not request.id then return contract.find_implementations(PLUGIN) end
    local definition, err = contract.get(PLUGIN)
    if err then return nil, err end
    local binding, open_err = definition:open(request.id)
    if open_err then return nil, open_err end
    if not binding or not contract.is(binding, PLUGIN) then
        return nil, errors.new({ kind = errors.INVALID, message = "Unknown Work plugin " .. request.id,
            details = { code = "unknown_plugin", plugin = request.id } })
    end
    return binding:describe(table.create(0, 1))
end

return { run = run }
