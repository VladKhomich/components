-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")

local catalog_repo = require("catalog_repo")

return {
    get = fixture.get,
    set_plugin_state = catalog_repo.set_plugin_state,
    set_plugin_after = catalog_repo.set_plugin_after,
}
