-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local security = require("security")
local types = require("types")

type Methods = { [string]: (Methods, types.Row) -> (unknown, error?) }
local CONTRACTS: { [string]: string } = { board = "kickside.work:board", view = "kickside.work:view",
    packs = "kickside.work:packs", consumer_board = "kickside.work:consumer_board" }
local M = {}

local function open<Client>(name: types.ContractName): (Client?, error?)
    local id = CONTRACTS[name]
    local definition, err
    if id then definition, err = contract.get(id) end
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

function M.board(): (types.BoardClient?, error?) return open("board") end
function M.view(): (types.ViewClient?, error?) return open("view") end
function M.packs(): (types.PacksClient?, error?) return open("packs") end
function M.consumer_board(): (types.ConsumerBoardClient?, error?) return open("consumer_board") end

function M.call(method: string, input: types.Row, name: types.ContractName?): (unknown, error?)
    local client, err = open(name or "board")
    if err or not client then return nil, err end
    local methods = client :: Methods
    local fn = methods[method]
    if not fn then
        return nil, errors.new({ kind = errors.INTERNAL, message = "Work contract method unavailable", details = { code = "method_unavailable", method = method } })
    end
    return fn(methods, input)
end
return M
