-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local security = require("security")
local types = require("types")

local function templates(): (types.TemplatesClient?, error?)
    local definition, err = contract.get("kickside.work.templates:templates")
    if err then return nil, err end
    if not definition then
        return nil, errors.new({ kind = errors.UNAVAILABLE, message = "Templates contract unavailable",
            details = { code = "contract_unavailable" } })
    end
    local client, open_err = definition:with_actor(security.actor()):with_scope(security.scope()):open()
    if not client then return nil, open_err end
    return client :: types.TemplatesClient, nil
end

return { templates = templates }
