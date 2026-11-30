-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local M = {}

function M.invalid(message: string, details: { [string]: unknown }?): error
    local metadata = details or {}
    metadata.code = metadata.code or "invalid_request"
    return errors.new({ kind = errors.INVALID, message = message, details = metadata })
end

function M.invalid_code(code: string, message: string, details: { [string]: unknown }?): error
    local metadata = details or {}
    metadata.code = code
    return M.invalid(message, metadata)
end

function M.invalid_for(code: string): (string) -> error
    return function(message: string): error
        return M.invalid(message, { code = code })
    end
end

-- authorization distinguishes an explicit refusal from a failed lookup.
function M.authorization(err: error?): (boolean, error?)
    if not err then return true, nil end
    if err:kind() == errors.PERMISSION_DENIED then return false, nil end
    return false, err
end

function M.busy(): error
    return errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "board is busy", details = { code = "busy" } })
end

function M.head_changed(message: string?): error
    return errors.new({ kind = errors.CONFLICT, message = message or "Board head changed.", details = { code = "head_changed" } })
end

function M.generation_changed(generation: integer): error
    return errors.new({ kind = errors.CONFLICT, message = "schema generation changed",
        details = { code = "generation_changed", generation = generation } })
end

return M
