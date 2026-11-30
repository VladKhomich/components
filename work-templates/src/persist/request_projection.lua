-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local db = require("db")
local requests = require("requests")
local types = require("types")

type Receipt = { seq: integer, body: { actor: string?, source: string?, origin: types.Map?, command_key: string? } }
type Input = { thread_id: string, events: { Receipt }, projection: { body: types.Map }, range: { to_seq: integer } }

local function run(input: Input): ({ body: types.Map, last_seq: integer }?, error?)
    local matches: { { actor: string, key: string, seq: integer } } = {}
    for _, event in ipairs(input.events) do
        local body = event.body
        local key = body.origin and body.origin.request_key
        if body.source == "work-templates" and body.actor and type(key) == "string" and body.command_key == "apply/" .. key then
            matches[#matches + 1] = { actor = body.actor, key = key, seq = event.seq }
        end
    end
    local covered = { body = input.projection.body, last_seq = input.range.to_seq }
    if #matches == 0 then return covered, nil end
    return db.with_db(function(handle)
        return db.with_tx(handle, function(tx)
            for _, receipt in ipairs(matches) do
                local _, err = requests.complete(tx, input.thread_id, receipt.actor, receipt.key, receipt.seq)
                if err then return nil, err end
            end
            return covered, nil
        end)
    end)
end

return { run = run }
