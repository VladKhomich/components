-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local sql = require("sql")
local defaults = require("defaults")
local limits = require("limits")
local owner = require("owner")

local function run(input: { at: string })
    local now = assert(time.parse(time.RFC3339, input.at))
    local policy = assert(defaults.read())
    local settings = assert(limits.read())
    local db, err = sql.get("app:db")
    if not db then return nil, err end
    local result = owner.sweep(db, { policy = policy, retention_batch = settings.retention_batch, cleanup_batch = settings.cleanup_batch }, now)
    local _, release_err = db:release()
    if release_err then return nil, release_err end
    if not result.success then return nil, result.error end
    return result, nil
end

return { run = run }
