-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local failure = require("failure")
local types = require("types")
local M = {}

function M.open(id: string, binding: string?, context: types.JsonObject?): (unknown, error?)
    local definition, err = contract.get(id)
    if err then return nil, failure.coded(err, "contract_unavailable") end
    if context then definition = definition:with_context(context) end
    local handle, open_err = definition:open(binding)
    if open_err then return nil, failure.coded(open_err, "contract_unavailable") end
    return handle, nil
end

return M
