-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")

local M = {}
type Capture = { items: { types.CapturedProposalItem }, base: { [string]: integer } }
M.Capture = Capture

-- apply_items turns proposal items into apply items pinned to their base versions.
local function apply_items(list: { types.CapturedProposalItem }, base: { [string]: integer }): { types.ApplyItem }
    local items: { types.ApplyItem } = {}
    for i, item in ipairs(list) do
        items[i] = { product = item.product, set = item.set, clear = item.clear, unset = item.unset, status = item.status,
            expect_version = base[item.product.id] }
    end
    return items
end

-- plan_request is the apply request a proposal would make at the head it is
-- proposed against: propose plans it without appending, so values, references
-- and enforced checks are judged as the proposer, before the proposal exists.
function M.plan_request(captured: Capture, source: string?): types.ApplyRequest
    return { items = apply_items(captured.items, captured.base), mode = "atomic", source = source }
end

-- accept_request turns a proposal into the apply request that accepts it.
function M.accept_request(proposal: types.Proposal): types.ApplyRequest & { proposal_id: string }
    local items = apply_items(proposal.items, proposal.base)
    local origin: types.Origin = { type = "proposal", id = proposal.proposal_id }
    if proposal.origin.type and proposal.origin.id then origin = { type = tostring(proposal.origin.type), id = tostring(proposal.origin.id) } end
    return { items = items, mode = "atomic", expected_generation = proposal.generation, source = proposal.source,
        origin = origin, provenance = proposal.origin.provenance :: types.JsonObject?, proposal_id = proposal.proposal_id }
end

-- settled maps an accepted proposal's apply result to its final status:
-- accepted when applied, conflict when only stale versions stopped it (the
-- proposal can be decided again), failed when an item is refused outright.
function M.settled(applied: types.ApplyResult): types.DecisionStatus
    if applied.applied then return "accepted" end
    for _, o in ipairs(applied.outcomes) do
        local kind = o.outcome
        if kind ~= "conflict" and kind ~= "created" and kind ~= "updated" and kind ~= "unchanged" then return "failed" end
    end
    return "conflict"
end

function M.decision(proposal: types.Proposal): types.DecideResult
    return { proposal_id = proposal.proposal_id, status = proposal.status :: types.DecisionStatus, result = proposal.result }
end

function M.decided(status: string): error
    return errors.new({ kind = errors.CONFLICT, message = "proposal is " .. status, details = { code = "proposal_decided", status = status } })
end

return M
