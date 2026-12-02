-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local component = require("component")
local funcs = require("funcs")
local logger = require("logger")
local storage = require("storage")
local consts = require("consts")
local board_fold = require("board_fold")

local M = {}

function M.after_commit(input: storage.ProjectionInput): (storage.Published?, error?)
    local board_id = input.thread_id
    local _, err = funcs.call("kickside.work.command:publish_meta", { thread_id = board_id })
    if err then logger:warn("Work board metadata publication failed", { board_id = board_id, error = tostring(err) }) end
    local committed = input.range and input.range.to_seq
    if committed and board_id then
        local _, notify_err = component.notify_access(board_id, nil, { event = "work.board.invalidated" })
        if notify_err then logger:warn("Work board invalidation failed", { board_id = board_id, error = tostring(notify_err) }) end
        local notified: { [string]: boolean } = {}
        for _, raw in ipairs(input.events or {}) do
            if raw.type == consts.EVENTS.ITEM_LINKED or raw.type == consts.EVENTS.ITEM_UNLINKED then
                local event, decode_err = board_fold.decode(raw)
                if decode_err then logger:warn("Work relation invalidation event is malformed", { board_id = board_id, error = tostring(decode_err) }) end
                local target = event and event.seq <= committed and event.body.target
                if target and target.board ~= board_id and not notified[target.board] then
                    local _, notify_err = component.notify_access(target.board, nil, { event = "work.relations.invalidated" })
                    if notify_err then logger:warn("Work relation invalidation failed", { board_id = target.board, error = tostring(notify_err) }) end
                    notified[target.board] = true
                end
            end
        end
    end
    return { published = true }, nil
end

return M
