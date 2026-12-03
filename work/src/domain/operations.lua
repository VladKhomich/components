-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")
local M = {}

function M.pack_steps(owner: types.OperationRow): integer
    local plan = owner.data.plan :: types.PackPlan
    return 1 + #plan.views + #plan.automations + 1 + (owner.data.starter and 1 or 0)
end

function M.status(owner: types.OperationRow): types.OperationStatus
    local ids: { string } = {}
    if owner.kind == "move" then
        for _, item in ipairs((owner.data.plan :: types.MovePlan).items) do ids[#ids + 1] = item.item end
    end
    local total = #ids
    if owner.kind == "bulk" then total = #(owner.data.ids :: { string }) end
    if owner.kind == "pack" then total = M.pack_steps(owner) end
    local count = owner.counts
    return { bulk_id = owner.kind == "bulk" and owner.operation_id or nil, move_id = owner.kind == "move" and owner.operation_id or nil,
        operation_id = owner.kind == "pack" and owner.operation_id or nil,
        job_id = owner.job_id, status = owner.status == "finishing" and "running" or owner.status, total = total,
        processed = owner.processed, applied = count.applied or 0, unchanged = count.unchanged or 0, invalid = count.invalid or 0,
        denied = count.denied or 0, conflict = count.conflict or 0, unavailable = count.unavailable or 0, error_code = owner.error_code,
        item = owner.kind == "move" and (owner.data.plan :: types.MovePlan).item or nil, items = owner.kind == "move" and ids or nil }
end

return M
