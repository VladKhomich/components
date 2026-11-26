-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")
local M = { MAX_PEOPLE = 200 }

function M.check_rows(rows: { types.CapacityRow }): error?
    if #rows > M.MAX_PEOPLE then
        return errors.new({ kind = errors.INVALID, message = "Sprint capacity supports up to 200 people.",
            details = { code = "planning_capacity_row_limit" } })
    end
    local seen: { [string]: boolean } = {}
    for _, row in ipairs(rows) do
        if seen[row.person] then
            return errors.new({ kind = errors.INVALID, message = "Set one capacity amount per person.",
                details = { code = "planning_capacity_duplicate_person" } })
        end
        seen[row.person] = true
    end
    return nil
end

return M
