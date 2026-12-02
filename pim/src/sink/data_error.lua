-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sink_types = require("sink_types")
-- Data boundaries retain native classification beside their DataError fields.
local M = {}
local function boundary_code(kind: string, override: sink_types.CodeOverride?): sink_types.Code
    if override == "source_gap" then return "cursor_expired" end
    if override == "contract_unavailable" then return "provider_unavailable" end
    if override then return override end
    if kind == errors.INVALID then return "invalid_request" end
    if kind == errors.PERMISSION_DENIED then return "permission_denied" end
    if kind == errors.NOT_FOUND then return "not_found" end
    if kind == errors.CONFLICT then return "conflict" end
    if kind == errors.UNAVAILABLE then return "provider_unavailable" end
    return "provider_error"
end

function M.failure(err: error, scope: sink_types.Scope, override: sink_types.CodeOverride?): sink_types.Failure
    local kind = err:kind()
    local code = boundary_code(kind, override)
    if code == "provider_unavailable" or code == "provider_error" then scope = "provider" end
    local details = (err:details() or {}) :: sink_types.NativeDetails
    if type(details.code) ~= "string" or details.code == "" then details.code = code end
    details.kind, details.retryable = kind, err:retryable()
    return { success = false, error = { code = code, message = err:message(), retriable = err:retryable() == true, scope = scope,
        details = details } }
end

function M.publications(err: error): sink_types.Failure
    local details = err:details()
    if details and details.code == "cursor_expired" then return M.failure(err, "flow", "cursor_expired") end
    return M.failure(err, "flow", err:kind() == errors.INVALID and "invalid_config" or nil)
end

function M.write(err: error): sink_types.Failure
    local details = err:details()
    local kind = err:kind()
    if kind == errors.PERMISSION_DENIED or kind == errors.NOT_FOUND then return M.failure(err, "flow") end
    if details and (details.code == "unknown_source" or details.code == "catalog_not_initialized") then
        return M.failure(err, "flow")
    end
    if kind == errors.CONFLICT and details and details.code == "idempotency_conflict" then
        return M.failure(err, "item", "idempotency_conflict")
    end
    return M.failure(err, "item")
end

return M
