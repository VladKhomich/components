-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local ctx = require("ctx")
local failure = require("failure")
local requests = require("requests")
local stages = require("stages")
local types = require("types")
local M = { write = stages.launch }
local OUTCOMES: { [string]: string } = { completed = "passed", cancelled = "canceled", failed = "failed", terminated = "failed" }

function M.complete(input: unknown): ({ acknowledged: boolean }?, error?)
    local invalid = requests.parse("complete", input, "kickside.workflows:run_completion")
    if invalid then return nil, invalid end
    local envelope = input :: types.Completion
    local token, err = stages.token(envelope.token)
    if err or not token then return nil, err end
    if ctx.get("component_id") ~= token.board_id then return nil, failure.invalid("completion token targets another board", { code = "stage_token_board_mismatch" }) end
    local outcome = OUTCOMES[envelope.status]
    if not outcome then return nil, failure.invalid("terminal status required") end
    local _, finish_err = stages.finish(token, outcome, envelope.run_id)
    if finish_err then return nil, finish_err end
    return { acknowledged = true }, nil
end
return M
