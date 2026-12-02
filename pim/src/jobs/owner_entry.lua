-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local database = require("database")
local defaults = require("defaults")
local maintenance_repo = require("maintenance_repo")
local owner = require("owner")
local time = require("time")
local jobs_types = require("jobs_types")

local function run(_input: unknown): jobs_types.OwnerResult
    local base, err = defaults.read()
    if err or not base then return { success = false, error = err } end
    local result, db_err = database.with_db(function(db): (jobs_types.OwnerResult?, error?)
        local now = time.now()
        local cursor, read_err = maintenance_repo.position(db)
        if read_err then return nil, read_err end
        local next_cursor, more, deadline, page = owner.sweep(db, base, now, cursor)
        if not next_cursor then return page, nil end
        local _, save_err = database.with_tx("retention position", function(tx)
            return maintenance_repo.advance(tx, next_cursor)
        end, db)
        if save_err then return { success = false, deleted = page.deleted, catalogs = page.catalogs, error = save_err }, nil end
        page.needs_continue, page.sweep_complete, page.deadline_ms = more, not more, deadline
        return page, nil
    end)
    return result or { success = false, error = db_err }
end

return { run = run }
