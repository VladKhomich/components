-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local access = require("access")
local client = require("client")

local function handler()
    access.endpoint("list", "board_id", nil, client.call)
end

return { handler = handler }
