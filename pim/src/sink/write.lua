-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- The products sink applies one write by mapped product ID or SKU.
local writable_sink = require("writable_sink")
local catalog_client = require("catalog_client")
local types = require("types")

local data_error = require("data_error")
local sink_types = require("sink_types")

local M = {}

-- Write failures carry the DataError envelope and native classification.


local function fail(message: string, scope: sink_types.Scope, code: sink_types.CodeOverride, retriable: boolean?, details: sink_types.Details?): sink_types.WriteResult
    local kind = errors.INVALID
    if code == "permission_denied" then kind = errors.PERMISSION_DENIED
    elseif code == "not_found" then kind = errors.NOT_FOUND
    elseif code == "conflict" or code == "idempotency_conflict" then kind = errors.CONFLICT
    elseif code == "contract_unavailable" then kind = errors.UNAVAILABLE end
    local fields: { [string]: unknown } = { code = code, findings = details and details.findings }
    return data_error.failure(errors.new({ kind = kind, message = message, retryable = retriable == true, details = fields }), scope, code)
end

-- unresolved is true when an item failed only because a product, term or link
-- target it names is not in the catalog: a dependency a later delivery can
-- supply, so the engine retries instead of poisoning the item.
local function unresolved(findings: { types.Finding }): boolean
    if #findings == 0 then return false end
    for _, f in ipairs(findings) do
        if f.code ~= "invalid_reference" then return false end
    end
    return true
end

local SEP = string.char(31)
local INPUT_FIELDS: { [string]: boolean } = {
    sku = true, family = true, parent_sku = true, seq = true, status = true, set = true, clear = true, unset = true,
}

function M.write(req: sink_types.WriteRequest): sink_types.WriteResult
    local origin, origin_fail = writable_sink.origin(req)
    if not origin then
        local reported = origin_fail :: { error: { message: string, code: string } }
        return data_error.failure(errors.new({ kind = errors.INVALID, message = reported.error.message,
            retryable = false, details = { code = reported.error.code } }), "flow")
    end
    local config: sink_types.WriteConfig = req.config or {}
    local catalog_id = writable_sink.trim(config.catalog_id)
    if catalog_id == "" then return fail("config.catalog_id is required", "flow", "invalid_config") end
    if req.sink_op ~= "upsert" then return fail("unsupported sink_op " .. tostring(req.sink_op), "flow", "invalid_request") end
    local input = req.input
    if type(input) ~= "table" then return fail("sink input must be an object", "item", "invalid_request") end
    for field in pairs(input) do
        if not INPUT_FIELDS[field] then return fail("unsupported sink input field " .. tostring(field), "item", "invalid_request") end
    end
    if input.seq ~= nil and (type(input.seq) ~= "number" or not math.tointeger(input.seq)) then
        return fail("input.seq must be an integer", "item", "invalid_request")
    end
    if input.family ~= nil and type(input.family) ~= "string" then return fail("input.family must be a string", "item", "invalid_request") end
    local sku = writable_sink.trim(input.sku)
    if sku == "" then return fail("input.sku is required", "item", "invalid_request") end
    local key = writable_sink.trim(req.idempotency_key)
    if key == "" then return fail("idempotency_key is required", "item", "invalid_request") end
    local dest_ref = req.dest_ref
    local item: types.ApplyItem = { seq = input.seq, set = input.set, clear = input.clear, unset = input.unset, status = input.status }
    if dest_ref ~= nil then
        if type(dest_ref) ~= "table" or type(dest_ref.product_id) ~= "string" or dest_ref.product_id == "" then
            return fail("dest_ref.product_id is required", "item", "invalid_request")
        end
        item.product = { id = dest_ref.product_id }
        item.expect_version = "any"
    else
        item.product = { sku = sku }
        item.upsert = true
        item.create = { family = input.family, parent = input.parent_sku ~= nil and { sku = input.parent_sku } or nil }
    end
    local request: types.ApplyRequest & { catalog_id: string } = {
        catalog_id = catalog_id, items = { item }, source = config.source, origin = { type = "automation", id = origin },
        idempotency = { namespace = "sink", key = origin .. SEP .. "upsert" .. SEP .. key }, trace_context = req.trace_context }
    local catalog, open_err = catalog_client.open()
    if open_err then return data_error.failure(open_err, "provider", "contract_unavailable") end
    local out, err = catalog:apply(request)
    if err then return data_error.write(err) end
    if not out then return fail("apply returned no result", "provider", "contract_unavailable", true) end
    local o = out.outcomes[1]
    if o.outcome == "created" then return { success = true, result = "created", dest_ref = { product_id = o.product_id } } end
    if o.outcome == "updated" then return { success = true, result = "updated", dest_ref = { product_id = o.product_id } } end
    if o.outcome == "unchanged" then return { success = true, result = "noop", dest_ref = { product_id = o.product_id } } end
    local findings = o.findings
    local details: sink_types.Details? = findings and { findings = findings } or nil
    if o.outcome == "conflict" then return fail("product changed concurrently", "item", "conflict", true, details) end
    if o.outcome == "forbidden" then return fail("source may not write these values", "item", "permission_denied", false, details) end
    if findings and unresolved(findings) then
        -- A missing value reference names its attribute.
        if dest_ref and #findings == 1 and not findings[1].attribute then
            return fail("mapped product not found", "item", "not_found", false, details)
        end
        return fail("a product, term or link target this write names is not in the catalog yet", "item", "dependency_missing", true, details)
    end
    return fail("product values are invalid", "item", "invalid_request", false, details)
end

return M
