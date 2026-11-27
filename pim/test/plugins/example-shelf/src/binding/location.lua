-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
type Request = { catalog_id: string, ids: { string } }
local LOCATIONS = { main = "Main stockroom" }

local function resolve(input: Request)
    local ids: { string } = {}
    for _, id in ipairs(input.ids) do
        if LOCATIONS[id] then ids[#ids + 1] = id end
    end
    return { ids = ids }
end

local function describe(input: Request)
    local targets: { [string]: { label: string } } = {}
    for _, id in ipairs(resolve(input).ids) do
        targets[id] = { label = LOCATIONS[id] }
    end
    return { targets = targets }
end

return { resolve = resolve, describe = describe }
