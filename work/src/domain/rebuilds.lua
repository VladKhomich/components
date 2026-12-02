-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")
local M = {}

function M.blocked(job_type: unknown, state: types.JsonObject?, fields: { types.Field }, used: { [string]: boolean }): boolean
    if job_type == "reindex" then
        if not state or state.fields == nil then return true end
        for _, code in ipairs(state.fields :: { string }) do if used[code] then return true end end
    else
        for _, field in ipairs(fields) do if (field.rollup or field.formula) and used[field.code] then return true end end
    end
    return false
end

return M
