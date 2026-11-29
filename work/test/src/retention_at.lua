-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local database = require("database")
local defaults = require("defaults")
local limits = require("limits")
local owner = require("owner")
local types = require("types")

local function run(input: { at: string }): (types.Result?, error?)
    local now = assert(time.parse(time.RFC3339, input.at))
    local policy = assert(defaults.read())
    local settings = assert(limits.read())
    local result, err = database.with_db(function(db)
        return owner.sweep(db, { policy = policy, retention_batch = settings.retention_batch, cleanup_batch = settings.cleanup_batch }, now), nil
    end)
    if not result then return nil, err end
    if not result.success then return nil, result.error end
    return result, nil
end

return { run = run }
