-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local database = require("database")
local contract = require("contract")
local time = require("time")
local owner = require("owner")
local policy = require("policy")

local function run(input)
    local settings = assert(assert(contract.get("kickside.settings:settings")):open())
    local configured = assert(settings:get_namespace({ namespace = "kickside.pim" }))
    assert(configured.success, tostring(configured.error))
    local base = configured.values
    for key, value in pairs(input.policy or {}) do base[key] = value end
    local result = assert(database.with_db(function(db)
        return owner.sweep(db, policy.effective(base), time.unix(input.now, 0)), nil
    end))
    assert(result.success, tostring(result.error))
    return result
end

return { run = run }
