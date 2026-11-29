-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local function run(input: { code: string }): { code: string }
    return { code = input.code:lower() }
end

return { run = run }
