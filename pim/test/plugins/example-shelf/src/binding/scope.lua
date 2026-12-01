-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local store = require("store")
local types = require("types")

local function match(request: types.ScopeMatchRequest): (types.ScopeMatchResult?, error?)
    return store.with_db(function(db)
        return store.match(db, request)
    end)
end

return { match = match }
