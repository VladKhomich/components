-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local attachment_repo = require("attachment_repo")
local storage = require("storage")
local time = require("time")
local M = {}

function M.attached(input: { board_id: string, attachment_id: string }): (boolean?, error?)
    return storage.with_db(function(db)
        return storage.with_tx(db, function(tx) return attachment_repo.attach(tx, input) end)
    end)
end

function M.retire(id: string): (boolean?, error?)
    return storage.with_db(function(db)
        return storage.with_tx(db, function(tx)
            return attachment_repo.retire(tx, id, time.now():unix_nano() // 1000000)
        end)
    end)
end

return M
