-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Opens the catalog contract under the caller's actor and scope.
local contract = require("contract")
local security = require("security")
local error_envelope = require("error_envelope")
local types = require("types")
local M = {}

function M.open(): (types.Catalog?, error?)
    local def, err = contract.get("kickside.pim:catalog")
    if err then return nil, error_envelope.wrap(err, "catalog contract lookup", { code = "contract_unavailable" }) end
    if not def then return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "catalog contract unavailable", details = { code = "contract_unavailable" } }) end
    local client, oerr = def:with_actor(security.actor()):with_scope(security.scope()):open()
    if oerr then return nil, error_envelope.wrap(oerr, "catalog contract open", { code = "contract_unavailable" }) end
    if not client then return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "catalog contract open returns no client", details = { code = "contract_unavailable" } }) end
    return client :: types.Catalog, nil
end

return M
