-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local ctx = require("ctx")
local db = require("db")
local index_repo = require("index_repo")

local function delete(): ({ success: boolean }?, error?)
    local attachment = ctx.get("component_id") :: string
    local done, cleanup_err = db.with_tx(function(tx: db.Transaction, sqlite: boolean): (boolean?, error?)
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
    if cleanup_err then return nil, cleanup_err end
    if not done then
        return nil, errors.new({ kind = errors.CONFLICT, retryable = true, message = "search attachment cleanup has another page",
            details = { code = "cleanup_pending", cleanup_pending = true, needs_continue = true } })
    end
    return { success = true }, nil
end

return { delete = delete }
