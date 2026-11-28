-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local security = require("security")
local types = require("types")
local read_types = require("read_types")
local funcs = require("funcs")

local THREADS = "kickside.core:threads"

local M = {}

function M.open(actor: security.Actor?, scope: security.Scope?): (types.ThreadClient?, error?)
    local def, err = contract.get(THREADS)
    if err then return nil, errors.wrap(err, "threads contract unavailable") end
    if not def then return nil, errors.new({ details = { code = "contract_unavailable" }, kind = errors.UNAVAILABLE, message = "threads contract unavailable" }) end
    local client, oerr = def:with_actor(actor or security.actor()):with_scope(scope or security.scope()):open()
    if oerr then return nil, errors.wrap(oerr, "threads open failed") end
    if type(client) ~= "table" and type(client) ~= "userdata" then
        return nil, errors.new({ details = { code = "contract_unavailable" }, kind = errors.UNAVAILABLE, message = "threads open returned no client" })
    end
    return client :: types.ThreadClient, nil
end

function M.prune_boundary(board_id: string): (integer?, error?)
    local client, err = M.open()
    if err or not client then return nil, err end
    local boundary, read_err = client:prune_boundary({ thread_id = board_id })
    return boundary and boundary.max_pruned_seq, read_err
end

function M.projection_cursor(board_id: string, kind: string, projection_key: string?): (read_types.ProjectionPosition?, error?)
    local result, err = funcs.call("kickside.work.read:projection_cursor",
        { board_id = board_id, kind = kind, projection_key = projection_key })
    return result :: read_types.ProjectionPosition?, err
end

return M
