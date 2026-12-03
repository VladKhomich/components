-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local work = require("work")

local M = { missing_client = false }

function M.board(): (work.BoardClient?, error?)
    if M.missing_client then return nil, nil end
    local schema: unknown = { generation = 1 }
    local client: unknown = { get_schema = function() return schema :: work.SchemaView, nil end }
    return client :: work.BoardClient, nil
end

return M
