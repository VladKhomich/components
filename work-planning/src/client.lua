-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local security = require("security")
local types = require("types")

local function open<Client>(id: string): (Client?, error?)
    local definition, err = contract.get(id)
    if err then return nil, err end
    if not definition then
        return nil, errors.new({ kind = errors.UNAVAILABLE, message = "Planning contract unavailable",
            details = { code = "contract_unavailable" } })
    end
    local client, open_err = definition:with_actor(security.actor()):with_scope(security.scope()):open()
    if not client then return nil, open_err end
    return client :: Client, nil
end

local function planning(): (types.PlanningClient?, error?)
    return open("kickside.work.planning:planning")
end

local function sprints(): (types.SprintsClient?, error?)
    return open("kickside.work.planning:sprints")
end

return { planning = planning, sprints = sprints }
