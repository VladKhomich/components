-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local trim = require("text").trim
local types = require("types")
local M = {}

function M.display(meta: types.Row): types.BoardMeta
    local title = trim(meta.title)
    return { title = title ~= "" and title or "Board",
        description = type(meta.description) == "string" and meta.description or "",
        icon = type(meta.icon) == "string" and meta.icon or "",
        ui_app = type(meta.ui_app) == "string" and meta.ui_app or "" }
end

return M
