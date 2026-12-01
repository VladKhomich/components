-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local security = require("security")

return { run = function(request: { code: string })
    return { label = "Inspection " .. request.code, actor = security.actor():id() }, nil
end }
