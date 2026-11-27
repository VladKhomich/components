-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local error_envelope = require("error_envelope")
local M = {}

-- invalid is the error of a request that cannot be served as stated.
function M.invalid(message: string, details: { [string]: unknown }?): error
    local d = details or {}
    d.code = d.code or "invalid_request"
    return errors.new({ kind = errors.INVALID, retryable = false, message = message, details = d })
end

-- coded supplies a boundary code while retaining the source error's fields.
function M.coded(err: error, code: string): error
    local details = err:details()
    if details and type(details.code) == "string" and details.code ~= "" then return err end
    return error_envelope.wrap(err, "PIM boundary", { code = code })
end

function M.corrupt(message: string, field: string?): error
    return errors.new({kind=errors.INTERNAL,retryable=false,message=message,details={code="row_corrupt",field=field}})
end

function M.catalog_not_initialized(): error
    return errors.new({ kind = errors.CONFLICT, retryable = false,
        message = "catalog initialization did not complete; retry creation with a new idempotency key",
        details = { code = "catalog_not_initialized" } })
end

function M.unknown_source(source: string): error
    function M.catalog_not_found(message: string?): error
    return errors.new({ kind = errors.NOT_FOUND, message = message or "catalog not found", details = { code = "catalog_not_found" } })
end

function M.product_not_found(message: string?): error
    return errors.new({ kind = errors.NOT_FOUND, message = message or "product not found", details = { code = "product_not_found" } })
end

function M.plugin_inactive(plugin: string): error
    return errors.new({ kind = errors.NOT_FOUND, retryable = false, message = "plugin is inactive", details = { code = "plugin_inactive", plugin = plugin } })
end

function M.authentication_required(): error
    return errors.new({ kind = errors.PERMISSION_DENIED, message = "authentication required", details = { code = "authentication_required" } })
end

function M.projection_behind(message: string, applied_seq: integer?): error
    return errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = message,
        details = { code = "projection_behind", applied_seq = applied_seq } })
end

return M.invalid("unknown source " .. source, {code="unknown_source",source=source})
end
function M.catalog_not_found(message: string?): error
    return errors.new({ kind = errors.NOT_FOUND, message = message or "catalog not found", details = { code = "catalog_not_found" } })
end

function M.product_not_found(message: string?): error
    return errors.new({ kind = errors.NOT_FOUND, message = message or "product not found", details = { code = "product_not_found" } })
end

function M.plugin_inactive(plugin: string): error
    return errors.new({ kind = errors.NOT_FOUND, retryable = false, message = "plugin is inactive", details = { code = "plugin_inactive", plugin = plugin } })
end

function M.authentication_required(): error
    return errors.new({ kind = errors.PERMISSION_DENIED, message = "authentication required", details = { code = "authentication_required" } })
end

function M.projection_behind(message: string, applied_seq: integer?): error
    return errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = message,
        details = { code = "projection_behind", applied_seq = applied_seq } })
end

return M
