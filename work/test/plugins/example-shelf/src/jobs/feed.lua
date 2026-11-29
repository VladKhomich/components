-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_client = require("board_client")
local db = require("db")
local repo = require("repo")
local label = require("label")

type Tick = {
    thread_id: string,
    projection: { id: string, kind: string, body: { worker_config: { attachment_id: string }, token: string? } },
    range: { from_seq: integer, to_seq: integer },
}
type Result = { last_seq: integer, patch: { token: string }? }

local function run(input: Tick): (Result?, error?)
    local body = input.projection.body
    local id = body.worker_config.attachment_id
    local board, open_err = board_client.board()
    if not board then return nil, open_err end
    local page, feed_err = board:plugin_feed({ board_id = input.thread_id, attachment_id = id,
        plugin = "example.shelf:plugin", kind = input.projection.kind, projection_id = input.projection.id, token = body.token })
    if not page then return nil, feed_err end
    return db.with_tx(function(tx): (Result?, error?)
        local row, lock_err = repo.lock(tx, id)
        if lock_err then return nil, lock_err end
        if not row or not row.active then
            return nil, errors.new({ kind = errors.CONFLICT, message = "Shelf attachment is inactive",
                details = { code = "shelf_attachment_inactive" } })
        end
        local waiting = input.range.from_seq - 1
        if not body.token or page.reset then
            local drained, drain_err = repo.drain(tx, id)
            if drain_err then return nil, drain_err end
            if not drained then return { last_seq = waiting }, nil end
        end
        for _, item in ipairs(page.changes) do
            local shelved = item.life == "live" and item.state == "shelved"
                and label.clean(item.values and item.values.shelf_label) ~= nil
            local _, err = repo.record(tx, id, item.item_id, shelved)
            if err then return nil, err end
        end
        return { last_seq = page.done and input.range.to_seq or waiting, patch = { token = page.token } }, nil
    end)
end

return { run = run }
