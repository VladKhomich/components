-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local scope_matches = require("scope_matches")
local types = require("types")

return { run = function(request: types.ScopeMatchRequest): (types.ScopeMatchResult?, error?)
    return scope_matches.page("pim_test_compliance_replica", { region = "region" }, request)
end }
