-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local funcs = require("funcs")
local consts = require("consts")
local failure = require("failure")

local M = {}
type AdoptedAsset = { upload_id: string }

function M.adopt(catalog_id: string, version_id: string, upload_id: string, lease_until: string): (AdoptedAsset?, error?)
    local result, err = funcs.call("kickside.uploads:adopt_component_upload",
        { component_id = catalog_id, version_id = version_id, upload_id = upload_id, lease_until = lease_until })
    if err then return nil, err end
    if not result then return nil, failure.corrupt("asset adoption returned no version") end
    return result :: AdoptedAsset, nil
end

function M.reap(catalog_id: string, version_id: string): (boolean?, error?)
    local result, err = funcs.call("kickside.uploads:reap_component_upload",
        { component_id = catalog_id, version_id = version_id, owner_impl = consts.CATALOG_IMPL })
    if err then return nil, err end
    local reply: unknown = result
    local deleted = type(reply) == "table" and (reply :: { deleted: unknown }).deleted
    if type(deleted) ~= "boolean" then return nil, failure.corrupt("asset collection returned no result") end
    return deleted, nil
end

return M
