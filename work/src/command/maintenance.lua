-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local consts = require("consts")
local types = require("types")
local writer = require("writer")
local M = {}

function M.rank_range(board_id: string, range: types.RankRange, count: integer, trace: types.TraceContext?, deadline: types.Deadline): error?
    local event: types.Event = { trace_context = trace, type = consts.EVENTS.RANK_REBALANCED, subject = "rank",
        body = { range = range, count = count, source = "rebalance" } }
    local _, err = writer.system(board_id, nil, { { group = "rank", events = { event }, ops = {}, caller_expect = false } }, {}, deadline)
    return err
end

function M.rebuild_range(board_id: string, range: types.RecomputeRange, trace: types.TraceContext?, deadline: types.Deadline): error?
    local event: types.Event = { trace_context = trace, type = consts.EVENTS.ROLLUPS_RECOMPUTED, subject = "recompute",
        body = { recompute = range, source = "recompute" } }
    local _, err = writer.system(board_id, nil, { { group = "recompute", events = { event }, ops = {}, caller_expect = false } }, {}, deadline)
    return err
end

return M
