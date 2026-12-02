-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local ctx = require("ctx")
local db = require("db")
local repo = require("repo")
local work = require("work")
local M = {}

function M.attached(input: work.PluginActivation): (boolean?, error?)
    return db.with_db(function(ex)
        return repo.attach(ex, input.attachment_id, input.board_id)
    end)
end

function M.detached(input: work.PluginDetachment): (boolean?, error?)
    return db.with_db(function(ex)
        return repo.detach(ex, input.attachment_id)
    end)
end

function M.delete(): ({ success: boolean }?, error?)
    local id = ctx.get("component_id") :: string
    local done, err = db.with_tx(function(tx): (boolean?, error?)
        local row, lock_err = repo.lock(tx, id)
        if lock_err then return nil, lock_err end
        if not row then return true, nil end
        local drained, drain_err = repo.drain(tx, id)
        if drain_err or not drained then return drained, drain_err end
        return repo.remove_attachment(tx, id)
    end)
    if err then return nil, err end
    if not done then
        return nil, errors.new({ kind = errors.CONFLICT, retryable = true, message = "Shelf cleanup has another page",
            details = { code = "cleanup_pending", cleanup_pending = true, needs_continue = true } })
    end
    return { success = true }, nil
end

return M
