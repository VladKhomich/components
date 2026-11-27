-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")
local M = {}

function M.normalize(input: types.TypeFunctionRequest): types.NormalizeResult
    local results: { types.Normalized } = {}
    for i, value in ipairs(input.values) do
        if type(value) == "string" then
            results[i] = { value = value:match("^%s*(.-)%s*$"):upper() }
        else
            results[i] = { error = "Enter the bin as text." }
        end
    end
    return { results = results }
end

function M.validate(input: types.TypeFunctionRequest): types.ValidateResult
    local results: { { findings: { types.TypeFinding } } } = {}
    for i, value in ipairs(input.values) do
        local valid = type(value) == "string" and value:match("^[A-Z]+%-%d+$")
        results[i] = { findings = valid and {} or {
            { code = "shelf_bin_format", message = "Use a bin code such as A-12." },
        } }
    end
    return { results = results }
end

function M.check(input: types.CheckInput): types.CheckResult
    local bin = input.view["shelf.bin"]
    if bin and bin[""] then return { findings = {} } end
    return { findings = { { code = "shelf_bin_missing", attribute = "shelf.bin", message = "Assign a shelf bin." } } }
end

return M
