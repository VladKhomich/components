-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local failure = require("failure")
local M = {}

function M.open(id: string, binding: string?, code: string?): (unknown, error?)
    local definition, err = contract.get(id)
    if err then return nil, failure.coded(err, code or "contract_unavailable") end
    local handle, open_err = definition:open(binding)
    if open_err then return nil, failure.coded(open_err, code or "contract_unavailable") end
    return handle, nil
end

return M
