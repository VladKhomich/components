-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local attachment_repo = require("attachment_repo")
local mark_repo = require("mark_repo")
local storage = require("storage")
local M = {}

function M.attached(input: { board_id: string, attachment_id: string }): (boolean?, error?)
    return storage.with_db(function(db)
        return storage.with_tx(db, function(tx) return attachment_repo.attach(tx, input) end)
    end)
end

function M.teardown(id: string): (boolean?, error?)
    return storage.with_db(function(db)
        return storage.with_tx(db, function(tx)
            local position, lock_err = attachment_repo.lock(tx, id)
            if lock_err then return nil, lock_err end
            if not position then return true, nil end
            local complete, page_err = attachment_repo.delete_page(tx, id)
            if page_err or not complete then return complete, page_err end
            local _, mark_err = mark_repo.delete(tx, id)
            if mark_err then return nil, mark_err end
            return attachment_repo.drain(tx, id)
        end)
    end)
end

return M
