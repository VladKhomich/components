-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local store = require("store")

local M = {}
local CACHE = "app:plugin_lifecycle_trace"

function M.start(catalog_id: string, failure_kind: string?)
    local cache = assert(store.get(CACHE))
    assert(cache:set(catalog_id, { calls = {}, failure_kind = failure_kind }, 60))
    cache:release()
end

function M.read(catalog_id: string)
    local cache = assert(store.get(CACHE))
    local trace, err = cache:get(catalog_id)
    cache:release()
    assert(not err or err:kind() == errors.NOT_FOUND, tostring(err))
    return trace
end

function M.record(catalog_id: string, call: string)
    local trace = M.read(catalog_id)
    if not trace then return nil end
    trace.calls[#trace.calls + 1] = call
    local failure_kind = trace.failure_kind
    if failure_kind == errors.UNAVAILABLE then trace.failure_kind = nil end
    local cache = assert(store.get(CACHE))
    assert(cache:set(catalog_id, trace, 60))
    cache:release()
    return failure_kind
end

function M.attached(input)
    local kind = M.record(input.catalog_id, "attached")
    if kind then
        return nil, errors.new({ kind = kind, retryable = kind == errors.UNAVAILABLE, message = "fixture attach refused" })
    end
    return {}, nil
end

function M.detached(input)
    M.record(input.catalog_id, "detached")
    return {}, nil
end

return M
