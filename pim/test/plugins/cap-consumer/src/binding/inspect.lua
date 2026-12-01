-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")

local function run(request: { code: string })
    local definition, err = contract.get("example.cap.consumer:inspection")
    if err and err:kind() == errors.NOT_FOUND then return { available = false }, nil end
    if err or not definition then return nil, err end

    local provider, open_err = definition:open()
    if open_err then
        local kind = open_err:kind()
        if kind == errors.NOT_FOUND or kind == errors.PERMISSION_DENIED then return { available = false }, nil end
        return nil, open_err
    end
    local result, call_err = provider:label(request)
    if call_err then return nil, call_err end
    return { available = true, label = result.label, actor = result.actor }, nil
end

return { run = run }
