-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local json = require("json")
local shape = require("shape")
local types = require("types")
local wait = require("wait")

local INPUT_SCHEMA = shape.tolerant(assert(json.decode([==[{"type":"object","properties":{"board_id":{"type":"string","minLength":1,"description":"Board component id."},"item":{"type":"string","minLength":1,"description":"Immutable item id on the board."},"state":{"type":"string","minLength":1,"description":"Exact single item state id to match."},"cursor":{"type":"object","properties":{"seq":{"type":"integer","minimum":0,"description":"Last sequence from WorkListChanges.next; preserve unchanged, or start with zero."},"item_id":{"type":"string","description":"Visible anchor item id from WorkListChanges.next, or an empty string; preserve unchanged."},"position":{"type":"string","maxLength":128,"description":"Opaque scan anchor when the last examined item was hidden; preserve unchanged."},"access":{"type":"string","description":"Access fingerprint from WorkListChanges.next; preserve unchanged to detect visibility changes."},"floor":{"type":"integer","minimum":0,"description":"Feed floor admitted at bootstrap; preserve the returned value unchanged."}},"additionalProperties":false,"required":["seq","item_id"],"description":"Optional cursor from a previous wait. This invocation checks the current item state."}},"required":["board_id","item","state"],"additionalProperties":false}]==])) :: types.Map)
local CONFIG_SCHEMA = shape.tolerant(assert(json.decode([==[{"type":"object","properties":{"timeout_ms":{"type":"integer","minimum":1,"maximum":60000,"default":30000,"title":"Timeout (milliseconds)"}},"additionalProperties":false}]==])) :: types.Map)

local function run(raw: unknown): (unknown, error?)
    local args = type(raw) == "table" and (raw :: types.Map) or {}
    local config = args.config or {}
    local err = shape.check(INPUT_SCHEMA, args.input, "Work wait input") or shape.check(CONFIG_SCHEMA, config, "Work wait config")
    if err then return nil, err end
    local input = args.input :: { board_id: string, item: string, state: string }
    return wait.wait(input.board_id, input.item, input.state, ((config :: { timeout_ms: integer? }).timeout_ms or 30000) :: integer)
end

return { run = run }
