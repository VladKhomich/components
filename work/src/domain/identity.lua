-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local hash = require("hash")
local M = {}

function M.attachment_id(board_id: string, plugin: string, generation: integer): string
    local digest = tostring(hash.sha256(board_id .. "\0" .. plugin .. "\0" .. generation))
    return digest:sub(1, 8) .. "-" .. digest:sub(9, 12) .. "-5" .. digest:sub(14, 16) .. "-8" .. digest:sub(18, 20) .. "-" .. digest:sub(21, 32)
end

return M
