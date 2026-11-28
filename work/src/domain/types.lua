-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local work = require("work")

type PluginChecks = {
    field: (work.FieldDecl, { work.PluginDecl }?, boolean?) -> (string?, error?),
    seam: (string, { work.PluginDecl }?, boolean?, string?) -> error?,
    guards: (work.Compiled) -> error?,
    scope: (work.Compiled, string) -> error?,
    predicates: work.PredicateHooks,
}

return { PluginChecks = PluginChecks }
