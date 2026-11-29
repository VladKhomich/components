-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local security = require("security")
local types = require("types")

local M = {}

local function open<Client>(id: string): (Client?, error?)
    local definition, err = contract.get(id)
    if err then return nil, errors.wrap(err, "Work contract lookup") end
    if not definition then
        return nil, errors.new({ kind = errors.UNAVAILABLE, message = "Work contract unavailable", details = { code = "contract_unavailable" } })
    end
    local client, open_err = definition:with_actor(security.actor()):with_scope(security.scope()):open()
    if open_err then return nil, errors.wrap(open_err, "Work contract open") end
    if not client then
        return nil, errors.new({ kind = errors.INTERNAL, message = "Work contract returns no client", details = { code = "contract_unavailable" } })
    end
    return client :: Client, nil
end

function M.board(): (types.BoardClient?, error?) return open("kickside.work:board") end
function M.view(): (types.ViewClient?, error?) return open("kickside.work:view") end
function M.packs(): (types.PacksClient?, error?) return open("kickside.work:packs") end
return M
