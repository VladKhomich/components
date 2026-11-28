-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local db = require("db")
local index_repo = require("index_repo")
local M = {}

function M.attached(input: { board_id: string, attachment_id: string }): (boolean?, error?)
    return db.with_tx(function(tx)
        return index_repo.attach(tx, input.attachment_id, input.board_id)
    end)
end

function M.detached(input: { board_id: string, attachment_id: string }): (boolean?, error?)
    return db.with_tx(function(tx): (boolean?, error?)
        local state, err = index_repo.lock_state(tx, input.attachment_id, input.board_id)
        if err then return nil, err end
        if not state or state.deleting then return true, nil end
        state.deleting = true
        return index_repo.save(tx, input.attachment_id, state)
    end)
end

function M.teardown(attachment: string): (boolean?, error?)
    return db.with_tx(function(tx: db.Transaction, sqlite: boolean): (boolean?, error?)
        local state, lock_err = index_repo.lock_state(tx, attachment)
        if lock_err then return nil, lock_err end
        if not state then return true, nil end
        state.deleting = true
        local generation = state.retired or (state.building and state.building.id) or (state.active and state.active.id)
        if generation then
            local drained, drain_err = index_repo.drain(tx, sqlite, generation)
            if drain_err then return nil, drain_err end
            if drained then
                if state.retired then state.retired = nil
                elseif state.building then state.building = nil
                else state.active = nil end
            end
        end
        if state.retired or state.building or state.active then
            local _, err = index_repo.save(tx, attachment, state)
            return false, err
        end
        return index_repo.delete_state(tx, attachment)
    end)
end

return M
