-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local access = require("access")
local component = require("component")
local domain = require("domain")
local identity = require("identity")
local threads = require("threads")
local security = require("security")
local types = require("types")

local function read(input: types.ProjectionRequest): (types.ProjectionPosition?, error?)
    if security.can("work.projection_cursor.read", "kickside.work.read:projection_cursor") ~= true then
        return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "projection cursor read denied", details = { code = "projection_cursor_denied" } })
    end
    local denial = access.admit(input.board_id)
    if denial then return nil, denial end
    local context, err = component.get_private_context(input.board_id)
    if err then return nil, err end
    local selected = context and (context :: domain.JsonObject)[identity.CONTEXT_KEY]
    if not selected then
        return nil, errors.new({ kind = errors.INTERNAL, message = "board execution identity is missing", details = { code = "row_corrupt" } })
    end
    local frame, resolve_err = identity.resolve(selected, {
        execution_root = input.board_id, deferred_owner = "kickside.work.read:projection_cursor",
    })
    if resolve_err or not frame then return nil, resolve_err :: error? end
    local selected_frame = frame :: { actor: security.Actor, scope: security.Scope }
    local client, open_err = threads.open(selected_frame.actor, selected_frame.scope)
    if open_err or not client then return nil, open_err end
    local pair, cursor_err = client:get_projection_cursor({
        thread_id = input.board_id, kind = input.kind, projection_key = input.projection_key,
    })
    if cursor_err or not pair then return nil, cursor_err end
    local cursor = (pair :: { cursor: types.ProjectionPosition }).cursor
    return { id = cursor.id, generation = cursor.generation, last_seq = cursor.last_seq, status = cursor.status }, nil
end

return { read = read }
