-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local funcs = require("funcs")
local types = require("types")

type Claim = { owner: string, conflicting: string?, attribute: types.PluginType?, check: types.PluginCheck?,
    scope: types.ScopeOption?, link: types.LinkKindOption?, app: types.UIApp?, pack: types.Pack? }
type Seams = { plugins: { types.PluginDiscovery }, claims: { [string]: Claim } }
type Binding = { run_async: (Binding, types.CheckInput) -> (funcs.Future?, error?) }
type Instance = {
    resolve: (self: Instance, request: types.JsonObject) -> (unknown, error?),
    describe: (self: Instance, request: types.JsonObject) -> (unknown, error?),
}

return {
    Claim = Claim,
    Seams = Seams,
    Binding = Binding,
    Instance = Instance,
}
