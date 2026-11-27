-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local storage_types = require("storage_types")
local work_types = require("work_types")
local access=require("access")
local types=require("types")
local M={}
function M.run(input: {board_id: string, seconds: number, budget: work_types.ReadBudget?}): (work_types.ReadStamp?,error?)
    return access.with_snapshot(input.board_id,nil,function(tx: storage_types.Executor,_board: unknown,_dialect: string): (work_types.ReadStamp?,error?)
        local _,err=tx:query("SELECT pg_sleep($1)",{input.seconds})
        if err then return nil,err end
        return {},nil
    end,nil,input.budget)
end
return M
