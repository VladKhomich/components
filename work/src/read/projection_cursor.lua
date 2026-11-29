-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local access = require("access")
local funcs = require("funcs")
local threads = require("threads")
local security = require("security")
local types = require("types")

local function read(input: types.ProjectionRequest): (types.ProjectionPosition?, error?)
    if security.can("work.projection_cursor.read", "kickside.work.read:projection_cursor") ~= true then
        return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "projection cursor read denied", details = { code = "projection_cursor_denied" } })
    end
    local denial = access.admit(input.board_id)
    if denial then return nil, denial end
    local result, err = funcs.call("kickside.work.read:projection_position", input)
    return result :: types.ProjectionPosition?, err
end

local function position(input: types.ProjectionRequest): (types.ProjectionPosition?, error?)
    local client, open_err = threads.open()
    if open_err or not client then return nil, open_err end
    local pair, cursor_err = client:get_projection_cursor({
        thread_id = input.board_id, kind = input.kind, projection_key = input.projection_key,
    })
    if cursor_err or not pair then return nil, cursor_err end
    local cursor = (pair :: { cursor: types.ProjectionPosition }).cursor
    return { id = cursor.id, generation = cursor.generation, last_seq = cursor.last_seq, status = cursor.status }, nil
end

return { read = read, position = position }
