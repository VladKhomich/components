-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")
local catalog = require("catalog")
local schemas = require("schemas")
local writable = require("writable")
local delivery_identity = require("delivery_identity")
local canonical = require("canonical")

local M = {}

local function invalid(code: string, message: string): error
    return errors.new({ kind = errors.INVALID, message = message, details = { code = code } })
end

local function failed(err: error): types.WriteResult
    local kind = err:kind()
    local details = err:details() or {}
    local code = details.code
    if type(code) ~= "string" then
        code = kind == errors.PERMISSION_DENIED and "permission_denied" or kind == errors.NOT_FOUND and "not_found"
            or kind == errors.CONFLICT and "conflict" or kind == errors.INVALID and "invalid_request" or "source_unavailable"
    end
    return { success = false, error = { code = code, message = err:message(), retriable = err:retryable() == true,
        scope = "item", kind = kind, details = details } }
end

function M.write(input: unknown): types.WriteResult
    if type(input) ~= "table" then return failed(invalid("invalid_request", "write requires an object")) end
    local req = input :: types.Write
    local origin, failure = writable.origin(req)
    if not origin then return failure :: types.WriteResult end
    if req.sink_op ~= "upsert" then return failed(invalid("unsupported_operation", "template action requires upsert")) end
    local identity, delivery = req.identity_key, req.idempotency_key
    if type(identity) ~= "string" or #identity == 0 or #identity > 2048 or type(delivery) ~= "string" or #delivery > 8192 then
        return failed(invalid("template_delivery_invalid", "occurrence and delivery identities are required"))
    end
    local generation, delivery_error = delivery_identity.attempt_generation(delivery, identity, "upsert")
    if not generation then
        local message = delivery_error == "malformed" and "Automation delivery identity is malformed"
            or "Automation delivery does not match the occurrence"
        return failed(invalid("template_delivery_invalid", message))
    end
    local config_err = schemas.check(schemas.config, req.config)
    if config_err then return failed(config_err) end
    local action = req.input
    if action == nil then action = {} end
    local input_err = schemas.check(schemas.input, action)
    if input_err then return failed(input_err) end
    local config = req.config :: types.Pinned
    local key, key_err = canonical.hash({ origin, identity })
    if key_err or not key then return failed(key_err or invalid("template_delivery_invalid", "cannot encode delivery identity")) end
    local result, err = catalog.instantiate({ board_id = config.board_id, template_id = config.template_id,
        version = config.version, key = key, overrides = action.overrides },
        "occurrence", generation > 0, req.trace_context)
    if err then return failed(err) end
    if not result then return failed(errors.new({ kind = errors.INTERNAL, message = "template apply returned no result", details = { code = "template_apply_missing" } })) end
    return { success = true, result = result.replayed and "noop" or "created", dest_ref = { item_id = result.outcomes[1].item } }
end

return M
