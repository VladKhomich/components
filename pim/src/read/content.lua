-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local security = require("security")

local M = {}
type ContentInfo = {
    filename: string, content_type: string, size: integer, checksum: string?,
    source_ref: { component_id: string?, upload_id: string },
}
type Provider = { get_info: (Provider, { format: string }) -> (ContentInfo?, error?) }

function M.content_info(version_id: string): (ContentInfo?, error?)
    local definition, err = contract.get("kickside.contract:content_provider")
    if err or not definition then return nil, err end
    local instance, open_err = definition:with_actor(security.actor()):with_scope(security.scope())
        :with_context({ upload_id = version_id }):open("kickside.uploads:content_provider")
    if open_err or not instance then return nil, open_err end
    local info, read_err = (instance :: Provider):get_info({ format = "raw" })
    if read_err and (errors.is(read_err, errors.NOT_FOUND) or errors.is(read_err, errors.PERMISSION_DENIED)) then
        return nil, nil
    end
    return info, read_err
end

return M
