-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local work = require("work")

local function guard(input: work.GuardRequest): work.GuardResult
    if input.item.values.dispatch_code then return { allow = true, findings = {} } end
    return { allow = false, findings = { { code = "dispatch_code_required", message = "Provide a dispatch code." } } }
end

local function operand(input: work.OperandRequest): unknown
    return (input.ref.config or {}).code or input.config.code
end

local function prepare(input: work.PrepareRequest): (work.PrepareResult?, error?)
    local title = input.input.title
    if type(title) ~= "string" or title == "" then
        return nil, errors.new({ kind = errors.INVALID, message = "Provide a dispatch title.",
            details = { code = "dispatch_title_required" } })
    end
    return { ops = { { op = "set", item = input.item, values = { title = title } } } }, nil
end

return { guard = guard, operand = operand, prepare = prepare }
