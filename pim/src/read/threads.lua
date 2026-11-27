-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local handles = require("handles")
local types = require("types")
local M = {}

function M.open(): (types.ThreadsClient?, error?)
    local handle, err = handles.open("kickside.core:threads")
    return handle :: types.ThreadsClient?, err
end

return M
