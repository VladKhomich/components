-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")

type Map = { [string]: unknown }
type Input = { op: string, board_id: string?, request: Map }
local function resolve(input: Input): (unknown, error?)
    local request = input.request
    local def = assert(contract.get("kickside.work:search_resolver"))
    local client, cerr = def:open(request.binding or "kickside.work.search:key")
    if cerr or not client then return nil, cerr end
    return client:resolve_ids({ board_id = input.board_id, query = request.query, limit = request.limit or 10,
        stamp = request.stamp, restricted = request.restricted == true })
end

return { resolve = resolve }
