-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local catalog_client = require("catalog_client")
local http_request = require("http_request")
local fail = http_request.fail
local M = {}


function M.get()
    local _, res, id, err = http_request.open()
    if err then return nil, err end
    if not res or not id then return end
    local values, read_err = catalog_client.policy_defaults({ catalog_id = id })
    if read_err then return fail(res, read_err) end
    res:write_json({ success = true, data = values })
end
return M
