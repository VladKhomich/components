-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local component = require("component")
local ctx = require("ctx")
local time = require("time")
local storage = require("storage")
local attachment_repo = require("attachment_repo")

local function delete(): ({ success: boolean }?, error?)
    local attachment = ctx.get("component_id") :: string
    local context, err = component.get_private_context(attachment)
    if err or not context then return nil, err end
    local board = context.board_id :: string
    return storage.with_db(function(db: storage.DB): ({ success: boolean }?, error?)
        return storage.with_tx(db, function(tx: storage.Transaction): ({ success: boolean }?, error?)
            local _, retire_err = attachment_repo.retire(tx, attachment, board, time.now():unix_nano() // 1000000)
            if retire_err then return nil, retire_err end
            return { success = true }, nil
        end)
    end)
end

return { delete = delete }
