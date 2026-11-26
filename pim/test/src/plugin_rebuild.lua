-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local schema_commands = require("schema_commands")
local function run(input: { catalog_id: string, plugin: string }): (unknown, error?)
    return schema_commands.rebuild_plugin(input.catalog_id, input.plugin)
end
return { run = run }
