-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local threads=require("threads")
local M={}
function M.run(input)
    local c,err=threads.open()
    if err then return nil,err end
    return threads.retire_subjects(c, input.catalog_id, { "p:absent" })
end
return M
