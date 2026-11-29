-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")
local M = {}

function M.merge(version: types.Version, overrides: types.Map?): (types.Preset?, error?)
    local base = version.record.preset
    local merged: types.Map = table.create(0, 1)
    for code, value in pairs(base.values or {}) do merged[code] = value end
    local allowed: { [string]: boolean } = {}
    for _, code in ipairs(version.record.override_fields) do allowed[code] = true end
    for code, value in pairs(overrides or {}) do
        if not allowed[code] then
            return nil, errors.new({ kind = errors.INVALID, message = "template does not allow overriding " .. code,
                details = { code = "template_override_denied" } })
        end
        merged[code] = value
    end
    local preset = { op = "create", type = base.type, parent = base.parent, state = base.state, values = merged }
    return preset, nil
end

return M
