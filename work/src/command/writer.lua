-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Writer checks the caller and board access.
local security = require("security")
local component = require("component")
local clock = require("clock")
local failure = require("failure")
local error_envelope = require("error_envelope")

local M = {}

-- stamp_now is the command time in canonical UTC precision.
function M.stamp_now(): string
    return clock.now()
end

-- Commands carry WRITE; read surfaces check READ independently.
function M.write_access(): integer
    return component.ACCESS.WRITE :: integer
end

function M.admin_access(): integer
    return component.ACCESS.ADMIN :: integer
end

function M.require_access(board_id: string, access: integer): error?
    if not security.actor() then return errors.new({ details = { code = "authentication_required" }, kind = errors.PERMISSION_DENIED, message = "an authenticated actor is required" }) end
    if board_id == "" then return failure.invalid("board_id required") end
    local _, err = component.validate_access(board_id, access)
    if err then
        local received = err :: error
        local details = received:details() or {}
        if received:kind() == errors.PERMISSION_DENIED and details.code == nil then
            return error_envelope.wrap(received, "board access denied", { code = "board_access_denied", board_id = board_id, access = access })
        end
        return errors.wrap(received, "board access denied")
    end
    return nil
end

-- actor_id names the caller; require_access has already refused calls without one.
function M.actor_id(): string
    return (security.actor() :: security.Actor):id()
end

function M.owner_access(board_id: string, actor_id: string): error?
    if M.actor_id() == actor_id then return nil end
    return M.require_access(board_id, M.admin_access())
end

return M
