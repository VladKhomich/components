-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local attachment_repo = require("attachment_repo")
local capacity_repo = require("capacity_repo")
local planning_db = require("planning_db")
local time = require("time")
local M = {}

function M.attached(input: { board_id: string, attachment_id: string }): (boolean?, error?)
    return planning_db.with_tx(function(tx)
        return attachment_repo.attach(tx, input.attachment_id, input.board_id)
    end)
end

function M.detached(input: { attachment_id: string }): (boolean?, error?)
    return planning_db.with_tx(function(tx)
        return attachment_repo.retire(tx, input.attachment_id, time.now():unix_nano() // 1000000)
    end)
end

function M.teardown(id: string): (boolean?, error?)
    return planning_db.with_tx(function(tx: planning_db.Transaction): (boolean?, error?)
        local _, retire_err = attachment_repo.retire(tx, id, time.now():unix_nano() // 1000000)
        if retire_err then return nil, retire_err end
        local more, page_err = capacity_repo.delete_page(tx, id, 100)
        if page_err then return nil, page_err end
        if more then return false, nil end
        return attachment_repo.delete(tx, id)
    end)
end

return M
