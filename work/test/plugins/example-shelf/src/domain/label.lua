-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local function clean(value: unknown): string?
    if type(value) ~= "string" then return nil end
    local trimmed = value:match("^%s*(.-)%s*$")
    if not trimmed or trimmed == "" or #trimmed > 64 then return nil end
    return trimmed
end

return { clean = clean }
