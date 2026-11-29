-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")
local component = require("component")
local writer = require("writer")
local funcs = require("funcs")
local read_threads = require("read_threads")
local threads = require("threads")
local consts = require("consts")
local limits = require("limits")
local receipts = require("receipts")
local M = {}

function M.cover(input: types.SyncRequest): (integer?, error?)
    local _, werr = component.validate_access(input.board_id, component.ACCESS.WRITE :: integer)
    if werr then
        if werr:kind() ~= errors.PERMISSION_DENIED then return nil, werr :: error end
        local aerr = writer.require_access(input.board_id, component.ACCESS.ADMIN :: integer)
        if aerr then return nil, aerr end
    end
    local max_ticks: integer? = nil
    if not input.command_key then
        local settings, err = limits.read()
        if err or not settings then return nil, err end
        max_ticks = settings.projection_catchup_ticks
    end
    local result, err = funcs.call("kickside.work.command:sync_position", { board_id = input.board_id,
        command_key = input.command_key, deadline = input.deadline, target_seq = input.target_seq, max_ticks = max_ticks })
    return result :: integer?, err :: error?
end

function M.position(input: types.SyncRequest & { max_ticks: integer }): (integer?, error?)
    local client, err = read_threads.open()
    if err or not client then return nil, err end
    if input.command_key then
        local head, herr = client:find({ thread_id = input.board_id, subject = receipts.subject(input.command_key) })
        if herr then return nil, herr end
        local version: integer? = nil
        if head then version = math.tointeger(tonumber((head :: { subject_version: unknown }).subject_version)) end
        if not version then return nil, errors.new({ kind = errors.INTERNAL, message = "command subject version is missing", details = { code = "row_corrupt" } }) end
        return version, nil
    end
    local caught, cerr = threads.catch_up(client, input.board_id, consts.PROJECTION_KIND, input.deadline, input.max_ticks, input.target_seq)
    if cerr or not caught then return nil, cerr end
    if not caught.done or not caught.last_seq then
        return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "board projection has not reached its command position", details = { code = "projection_pending" } })
    end
    return caught.last_seq, nil
end
return M
