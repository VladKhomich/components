-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local cleanup = require("cleanup")
local clock = require("clock")
local database = require("database")
local defaults = require("defaults")
local operations = require("operations")
local M = {}

function M.run(input: { board_id: string, kind: string, key: string }): (boolean?, error?)
    local base, err = defaults.read()
    if err or not base then return nil, err end
    return database.with_db(function(db)
        local before, cutoff_err = operations.audit_cutoff(db, input.board_id, base, clock.deadline(0, time.now()))
        if cutoff_err or not before then return nil, cutoff_err end
        local retired, retire_err = cleanup.retire_operation(db, input.board_id, before, input.kind, input.key)
        return retired, retire_err
    end)
end

return M
