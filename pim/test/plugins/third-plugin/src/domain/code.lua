-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")

local function normalize(input: types.TypeFunctionRequest): types.NormalizeResult
    local results: { types.Normalized } = {}
    for i, value in ipairs(input.values) do
        results[i] = { value = string.upper(string.match(value :: string, "^%s*(.-)%s*$")) }
    end
    return { results = results }
end

local function validate(input: types.TypeFunctionRequest): types.ValidateResult
    local results: { { findings: { types.TypeFinding } } } = {}
    for i, value in ipairs(input.values) do
        results[i] = { findings = string.match(value :: string, "^[A-Z][A-Z]%-%d%d$") and {} or {
            { code = "inspection_code_format", message = "Use a code such as AB-12." },
        } }
    end
    return { results = results }
end

local function check(input: types.CheckInput): types.CheckResult
    local code = input.view["inspection.code"]
    if code and code[""] then return { findings = {} } end
    return { findings = { { code = "inspection_code_missing", attribute = "inspection.code", message = "Enter a code." } } }
end

return { normalize = normalize, validate = validate, check = check }
