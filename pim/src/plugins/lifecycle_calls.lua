-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local catalog = require("catalog")
local failure = require("failure")
local types = require("types")

local M = {}

function M.validate_config(id: string, catalog_id: string, config: types.JsonObject): error?
    local binding, err = catalog.open(id)
    if err or not binding then return err end
    local _, verr = binding:validate_config({ catalog_id = catalog_id, config = config })
    if verr then return failure.coded(verr, "plugin_config_invalid") end
    return nil
end

return M
