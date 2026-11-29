-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local label = require("label")

local function run(input: { label: string }): ({ label: string }?, error?)
    local clean = label.clean(input.label)
    if not clean then
        return nil, errors.new({ kind = errors.INVALID, message = "A shelf label uses 1 to 64 bytes after trimming",
            details = { code = "shelf_label_invalid" } })
    end
    return { label = clean }, nil
end

return { run = run }
