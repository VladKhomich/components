-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local consts = require("consts")
local types = require("types")
local writer = require("writer")
local clock = require("clock")
local codec = require("codec")
local database = require("database")
local registry = require("registry")
local retention = require("retention")
local threads = require("threads")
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

-- release appends the registry release of the claim the row records and removes the
-- row. A claim already released needs only the row removal. A version conflict leaves
-- the row for the next run.
function M.release_prefix(c: types.ThreadClient, prefix: string, claim_version: integer, board_id: string, at: string): (boolean, error?)
    local write, werr = registry.release(c, prefix, claim_version, board_id, at)
    if werr then return false, werr end
    if write then
        local _, aerr = threads.append(c, board_id, { write })
        if aerr then
            if threads.mismatch(aerr, "version_mismatch") then return false, nil end
            return false, errors.wrap(aerr, "prefix release failed")
        end
    end
    local db, err = database.open()
    if not db then return false, err end
    local derr = retention.remove_prefix(db, prefix, board_id)
    db:release()
    if derr then return false, errors.wrap(derr, "prefix row delete failed") end
    return true, nil
end

function M.purge_items(client: types.ThreadClient, board_id: string, expired: { types.Row }): (integer?, error?)
    local purged = 0
    for _, item in ipairs(expired) do
        local id, err = codec.need(item, "item_id")
        if err or not id then return nil, err end
        local version, version_err = codec.need_int(item, "version")
        if version_err or not version then return nil, version_err end
        local subject = "i:" .. id
        local event: types.Event = { type = consts.EVENTS.ITEM_PURGED, subject = subject,
            body = { item = id, actor = writer.actor_id(), at = clock.now(), source = "retention" } }
        local _, append_err = threads.append(client, board_id, { { group = subject, ops = {}, events = { event },
            expect_subject = subject, expect_version = version, caller_expect = false } })
        if append_err and not threads.mismatch(append_err, "version_mismatch") then return nil, append_err end
        if not append_err then purged = purged + 1 end
    end
    return purged, nil
end

return M
