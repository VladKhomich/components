-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local consts = require("consts")
local failure = require("failure")
local json = require("json")
local policy = require("policy")
local types = require("types")
local values = require("values")

local M = {}
local EV = consts.EVENTS
local ROW_BYTES = 4194304
local ESCAPED_BYTE = 6
local ENVELOPE_BYTES = 64 * 1024
local FINDINGS_BYTES = 100 * 8192

-- Product patches and captured proposals have their own content budgets.
-- Findings are budgeted as encoded JSON. The margin covers keys and metadata.
local PRODUCT_BYTES = ESCAPED_BYTE * consts.LIMITS.document_bytes + FINDINGS_BYTES + ENVELOPE_BYTES
local BODY_BYTES: { [string]: integer } = {
    [EV.PRODUCT_CREATED] = PRODUCT_BYTES,
    [EV.PRODUCT_CHANGED] = PRODUCT_BYTES,
    [EV.PRODUCT_MOVED] = PRODUCT_BYTES,
    [EV.PRODUCT_RESTORED] = PRODUCT_BYTES,
    [EV.PRODUCT_CHECKED] = FINDINGS_BYTES + 160 * 1024,
    [EV.PROPOSAL_SUBMITTED] = ESCAPED_BYTE * (policy.KEYS.proposal_bytes.max :: integer) + ENVELOPE_BYTES,
}

local function too_large(kind: string, bytes: integer, limit: integer): error
    return failure.invalid("catalog event exceeds its byte budget", {
        code = kind == EV.SCHEMA_APPLIED and "schema_too_large" or "event_too_large",
        event = kind, bytes = bytes, limit_bytes = limit,
    })
end

function M.schema(body: types.SchemaBody): error?
    local content = values.canonical({ body.declaration, body.compiled })
    local fields = values.canonical({ generation = body.generation, class = body.class,
        changes = body.changes, plugin_configs = body.plugin_configs })
    local bytes = #content * ESCAPED_BYTE + #fields + ENVELOPE_BYTES
    if bytes > ROW_BYTES then return too_large(EV.SCHEMA_APPLIED, bytes, ROW_BYTES) end
    return nil
end

function M.check(events: { types.Event }): error?
    for _, event in ipairs(events) do
        local encoded, err = json.encode(event.body)
        if err or not encoded then
            return failure.invalid("catalog event body must be JSON serializable", { code = "invalid_event", event = event.type })
        end
        -- Threads counts these fields, including its default role and content type.
        local overhead = #event.type + #(event.subject or "") + #"user" + #"application/json"
        local external = event.external
        if external then overhead = overhead + #external.external_source + #external.external_id end
        -- Schema, terms, releases, plugins, assets, deletes and decisions use
        -- the remaining row budget for their request data and writer metadata.
        local limit = math.min(BODY_BYTES[event.type] or ROW_BYTES, ROW_BYTES - overhead)
        if #encoded > limit then return too_large(event.type, #encoded, limit) end
    end
    return nil
end

return M
