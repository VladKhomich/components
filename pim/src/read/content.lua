-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local security = require("security")
local types = require("types")

local M = {}

function M.content_info(version_id: string): (types.ContentInfo?, error?)
    local definition, err = contract.get("kickside.contract:content_provider")
    if err or not definition then return nil, err end
    local instance, open_err = definition:with_actor(security.actor()):with_scope(security.scope())
        :with_context({ upload_id = version_id }):open("kickside.uploads:content_provider")
    if open_err or not instance then return nil, open_err end
    local info, read_err = (instance :: types.ContentProvider):get_info({ format = "raw" })
    if read_err and (errors.is(read_err, errors.NOT_FOUND) or errors.is(read_err, errors.PERMISSION_DENIED)) then
        return nil, nil
    end
    return info, read_err
end

return M
