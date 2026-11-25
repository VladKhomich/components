-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local codec = require("codec")
local failure = require("failure")
local persist_types = require("persist_types")

local M = {}

function M.count_pending(ex: persist_types.Executor, catalog_id: string): (integer?, error?)
    local rows, err = ex:query("SELECT COUNT(*) AS n FROM kickside_pim_proposal WHERE catalog_id = $1 AND status = 'pending'", { catalog_id })
    if err then return nil, failure.coded(errors.wrap(err, "pending proposal count failed"), "internal") end
    if not rows or not rows[1] then return nil, failure.corrupt("pending proposal count returned no row") end
    return codec.need_int(rows[1], "n")
end

return M
