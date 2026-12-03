-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local component = require("component")
local consts = require("consts")
local deadline = require("deadline")
local index_rows = require("index_rows")
local failures = require("failures")
local database = require("database")
local limits = require("limits")
local read_threads = require("read_threads")
local threads = require("threads")
local types = require("types")

local M = {}

function M.batch(request: types.RecomputeRequest): (types.RecomputeResult?, error?)
    local settings, settings_err = limits.read()
    if settings_err or not settings then return nil, settings_err end
    local board_id = request.board_id
    local _, access_err = component.validate_access(board_id, component.ACCESS.ADMIN :: integer)
    if access_err then return nil, access_err :: error end
    local until_at, deadline_err = deadline.bound(request.deadline)
    if deadline_err or not until_at then return nil, deadline_err end
    local client, open_err = read_threads.open()
    if not client then return nil, open_err end
    local caught, catch_err = threads.catch_up(client, board_id, consts.PROJECTION_KIND, until_at, settings.projection_catchup_ticks)
    if catch_err or not caught or not caught.done then
        return nil, catch_err or errors.new({ kind = errors.UNAVAILABLE, retryable = true,
            details = { code = "contract_unavailable" }, message = "reindex waits for the projection" })
    end

    local result, err = database.with_tx(function(tx, dialect)
        return index_rows.backfill(tx, dialect, board_id, settings.rebuild_batch, settings.storage_batch)
    end)
    if err or not result then return nil, err end
    if result.completed then
        local publish_err = failures.publish(board_id)
        if publish_err then return nil, publish_err end
    end
    return { done = result.done }, nil
end

return M
