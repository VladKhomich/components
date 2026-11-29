-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")

type Tick = { thread_id: string, range: { from_seq: integer, to_seq: integer },
    projection: { id: string, kind: string,
        body: { worker_config: { attachment_id: string }, token: string?, last_change: integer? },
    },
}
type Result = { last_seq: integer, patch: { token: string, last_change: integer } }

local function run(input: Tick): (Result?, error?)
    local board, open_err = client.board()
    if not board then return nil, open_err end
    local projection = input.projection
    local page, feed_err = board:plugin_feed({ board_id = input.thread_id, plugin = "example.dispatch:plugin",
        kind = projection.kind, projection_id = projection.id, attachment_id = projection.body.worker_config.attachment_id,
        token = projection.body.token })
    if not page then return nil, feed_err end
    local last_change = (not page.reset and projection.body.last_change) or 0
    for _, item in ipairs(page.changes) do
        if item.updated_seq > last_change then last_change = item.updated_seq end
    end
    return { last_seq = page.done and input.range.to_seq or (input.range.from_seq - 1),
        patch = { token = page.token, last_change = last_change },
    }, nil
end

return { run = run }
