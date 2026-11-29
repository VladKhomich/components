-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local label = require("label")
local work = require("work")

local function evaluate(input: work.GuardRequest): work.GuardResult
    if label.clean(input.item.values.shelf_label) then
        return { allow = true, findings = table.create(1, 0) }
    end
    return { allow = false, findings = { { code = "shelf_label_required",
        message = "Give the item a shelf label before shelving it.", field = "shelf_label" } } }
end

return { evaluate = evaluate }
