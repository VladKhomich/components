-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local security = require("security")
local failure = require("failure")
local types = require("types")

local M = {}
local THREADS = "kickside.core:threads"

function M.open(): (types.ThreadsClient?, error?)
    local def, err = contract.get(THREADS)
    if err then return nil, failure.coded(errors.wrap(err, "threads contract unavailable"), "contract_unavailable") end
    if not def then return nil, errors.new({ kind = errors.UNAVAILABLE, message = "threads contract unavailable",
        details = { code = "contract_unavailable" } }) end
    local client, open_err = def:with_actor(security.actor()):with_scope(security.scope()):open()
    if open_err then return nil, failure.coded(errors.wrap(open_err, "threads open failed"), "contract_unavailable") end
    if type(client) ~= "table" and type(client) ~= "userdata" then
        return nil, errors.new({ kind = errors.UNAVAILABLE, message = "threads open returned no client",
            details = { code = "contract_unavailable" } })
    end
    return client :: types.ThreadsClient, nil
end

function M.find(client: types.ThreadsClient, thread_id: string): (types.ThreadHead?, error?)
    return client:find({ thread_id = thread_id })
end

function M.get_projection_cursor(client: types.ThreadsClient, address: types.ProjectionAddress): (types.ProjectionCursor?, error?)
    return client:get_projection_cursor(address)
end

function M.list_projections(client: types.ThreadsClient, thread_id: string, cursor: string?): (types.ProjectionPage?, error?)
    return client:list_projections({ thread_id = thread_id, limit = 200, projections_cursor = cursor })
end

function M.prune_boundary(client: types.ThreadsClient, thread_id: string): (integer?, error?)
    local result, err = client:prune_boundary({ thread_id = thread_id })
    if err then return nil, err end
    if not result then return nil, failure.corrupt("thread prune boundary returned no result") end
    return result.max_pruned_seq, nil
end

return M
