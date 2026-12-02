-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")
local catalog = require("catalog")
local schemas = require("schemas")
local writable = require("writable")
local delivery_identity = require("delivery_identity")
local canonical = require("canonical")
local envelope = require("envelope")

local M = {}

local function invalid(code: string, message: string): error
    return errors.new({ kind = errors.INVALID, message = message, details = { code = code } })
end

local function failed(err: error): types.WriteResult
    local details = err:details() or {}
    if type(details.code) ~= "string" then details.code = "template_action_failed" end
    return { success = false, error = { code = details.code :: string, message = err:message(), retriable = err:retryable() == true,
        scope = "item", kind = err:kind(), details = details } }
end

local function internal(code: string, message: string): types.WriteResult
    return failed(errors.new({ kind = errors.INTERNAL, message = message, details = { code = code } }))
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
    if key_err then return failed(envelope.wrap(key_err, "Hash template delivery identity", { code = "template_delivery_invalid" })) end
    if not key then return internal("template_delivery_invalid", "Delivery hashing returned no key") end
    local result, err = catalog.instantiate({ board_id = config.board_id, template_id = config.template_id,
        version = config.version, key = key, overrides = action.overrides },
        "occurrence", generation > 0, req.trace_context)
    if err then return failed(err) end
    local outcome = result and result.outcomes and result.outcomes[1]
    local item = outcome and outcome.item
    if not result or not item then return internal("template_apply_missing", "Work returned no item id for the template request") end
    return { success = true, result = result.replayed and "updated" or "created", dest_ref = { id = item } }
end

return M
