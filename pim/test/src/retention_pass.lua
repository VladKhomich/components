-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local database = require("database")
local defaults = require("defaults")
local owner = require("owner")
local policy = require("policy")

local function run(input)
    local base = assert(defaults.read())
    for key, value in pairs(input.policy or {}) do base[key] = value end
    local result = assert(database.with_db(function(db)
        return owner.sweep(db, policy.effective(base), input.now), nil
    end))
    assert(result.success, tostring(result.error))
    return result
end

return { run = run }
