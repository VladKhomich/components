-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Opens the catalog contract under the caller's actor and scope.
local contract = require("contract")
local security = require("security")
local error_envelope = require("error_envelope")
local M = {}

local CODE_BY_KIND: { [string]: string } = {
    [errors.INVALID] = "invalid_request",
    [errors.PERMISSION_DENIED] = "permission_denied",
    [errors.NOT_FOUND] = "not_found",
    [errors.CONFLICT] = "conflict",
    [errors.ALREADY_EXISTS] = "already_exists",
    [errors.UNAVAILABLE] = "unavailable",
    [errors.RATE_LIMITED] = "rate_limited",
    [errors.TIMEOUT] = "timeout",
    [errors.CANCELED] = "canceled",
    [errors.INTERNAL] = "internal",
    [errors.UNKNOWN] = "unknown",
}

type Input = { [string]: unknown }
type Catalog = { [string]: ((Catalog, Input) -> (unknown, error?))? }
M.Catalog = Catalog
function M.open(): (Catalog?, error?)
    local def, err = contract.get("kickside.pim:catalog")
    if err then return nil, error_envelope.wrap(err, "catalog contract lookup", { code = "contract_unavailable" }) end
    if not def then return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "catalog contract unavailable", details = { code = "contract_unavailable" } }) end
    local client, oerr = def:with_actor(security.actor()):with_scope(security.scope()):open()
    if oerr then return nil, error_envelope.wrap(oerr, "catalog contract open", { code = "contract_unavailable" }) end
    if not client then return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "catalog contract open returns no client", details = { code = "contract_unavailable" } }) end
    return client :: Catalog, nil
end

function M.call(method: string, input: Input): (unknown, error?)
    local client, err = M.open()
    if err or not client then return nil, err end
    local invoke = client[method]
    if not invoke then
        return nil, errors.new({ kind = errors.INTERNAL, message = "catalog contract has no method " .. method,
            details = { code = "contract_unavailable" } })
    end
    local result, method_err = invoke(client, input)
    if not method_err then return result, nil end
    local details = method_err:details()
    if details and type(details.code) == "string" and details.code ~= "" then
        return result, method_err
    end
    local code = CODE_BY_KIND[method_err:kind()] or "unknown"
    return result, error_envelope.wrap(method_err, "catalog " .. method, { code = code })
end
return M
