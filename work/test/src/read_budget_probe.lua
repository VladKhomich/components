-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local storage_types = require("storage_types")
local work_types = require("work_types")
local access = require("access")
local clock = require("clock")
local M = {}
function M.run(input: { board_id: string, elapsed_ms: integer, caller_ms: integer? }): (work_types.ReadStamp?, error?)
    clock.reset()
    local asked = input.caller_ms and { deadline = clock.deadline(input.caller_ms).at } or nil
    local result, err = access.with_snapshot(input.board_id, nil, function(_tx: storage_types.Executor, _board: unknown, _dialect: string): (work_types.ReadStamp?, error?)
        clock.advance(input.elapsed_ms)
        return {}, nil
    end, nil, asked)
    clock.clear()
    return result, err
end
return M
