-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local function run(input)
    return assert(assert(contract.get("kickside.core:threads")):open()):retire_subjects({
        thread_id = input.catalog_id, subjects = { "p:absent" },
    })
end
return { run = run }
