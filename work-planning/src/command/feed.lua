-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")
local attachment_repo = require("attachment_repo")
local capacity_repo = require("capacity_repo")
local planning_db = require("planning_db")
local M = {}
local BATCH = 100

type Projection = {
    thread_id: string,
    projection: { id: string, kind: string, body: {
        worker_config: { plugin: string, board_id: string, attachment_id: string },
        token: string?, capacity_after: string | false | nil,
    } },
    range: { from_seq: integer, to_seq: integer },
}
type Result = { last_seq: integer, patch: { token: string, capacity_after: string | false }? }

function M.run(input: Projection): (Result?, error?)
    local body = input.projection.body
    local config = body.worker_config
    if config.board_id ~= input.thread_id or config.plugin ~= "kickside.work.planning:plugin"
        or input.projection.kind ~= "kickside.work.planning:capacity_lifecycle" then
        return nil, errors.new({ kind = errors.INVALID, message = "Invalid Planning capacity projection.",
            details = { code = "planning_capacity_projection_invalid" } })
    end
    local handle, open_err = client.board()
    if not handle then return nil, open_err end
    local page, err = handle:plugin_feed({
        board_id = input.thread_id, plugin = config.plugin, attachment_id = config.attachment_id,
        projection_id = input.projection.id, kind = input.projection.kind, token = body.token,
    })
    if not page then return nil, err end
    if page.attachment_id ~= config.attachment_id then
        return nil, errors.new({ kind = errors.CONFLICT, message = "Planning attachment changed during the projection.",
            details = { code = "planning_attachment_unavailable" } })
    end
    local after = (page.reset or not body.token) and "" or body.capacity_after or nil
    local retired: { string } = {}
    for _, change in ipairs(page.changes) do
        if change.type == "sprint" and (change.life == "purged" or change.life == "moved") then
            retired[#retired + 1] = change.item_id
        end
    end
    local next_after: string? = nil
    if after then
        local sprints, list_err = planning_db.with_db(function(db: planning_db.DB): ({ string }?, error?)
            return capacity_repo.page_sprints(db, page.attachment_id, after, BATCH)
        end)
        if not sprints then return nil, list_err end
        if #sprints > 0 then
            local held, query_err = handle:query({
                board_id = input.thread_id, where = { field = "id", op = "in", value = sprints },
                min_seq = page.as_of, limit = #sprints, include_trashed = true, require_complete = true,
            })
            if not held then return nil, query_err end
            if held.after or held.incomplete or held.reindexing then
                return nil, errors.new({ kind = errors.UNAVAILABLE, message = "Sprint liveness is incomplete.",
                    details = { code = "planning_capacity_lifecycle_incomplete" } })
            end
            local present: { [string]: boolean } = {}
            for _, sprint in ipairs(held.items) do present[sprint.id] = true end
            for _, sprint in ipairs(sprints) do
                if not present[sprint] then retired[#retired + 1] = sprint end
            end
        end
        next_after = #sprints == BATCH and sprints[BATCH] or nil
    end
    if #retired > 0 then
        local _, fold_err = planning_db.with_tx(function(tx: planning_db.Transaction): (boolean?, error?)
            local _, fence_err = attachment_repo.fence(tx, page.attachment_id, input.thread_id)
            if fence_err then return nil, fence_err end
            return capacity_repo.retire_sprints(tx, page.attachment_id, retired)
        end)
        if fold_err then return nil, fold_err end
    end
    return { last_seq = page.done and not next_after and input.range.to_seq or input.range.from_seq - 1,
        patch = { token = page.token, capacity_after = next_after or false } }, nil
end

return M
