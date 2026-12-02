-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local capacity = require("capacity")
local close = require("close")
local close_reads = require("close_reads")
local capacity_reads = require("capacity_reads")
local edits = require("edits")
local reference = require("reference")
local schemas = require("schemas")
local json = require("json")
local roadmap = require("roadmap")

type Handler = (unknown) -> (unknown, error?)

local function validated(method: string, handler: Handler): Handler
    return function(input: unknown): (unknown, error?)
        local valid, err = json.validate(schemas[method].input, input)
        if err or not valid then
            return nil, errors.new({ kind = errors.INVALID, details = { code = "invalid_shape" },
                message = "Planning " .. method .. " request is malformed: " .. tostring(err) })
        end
        return handler(input)
    end
end

return {
    plan_close = validated("plan_close", close_reads.plan_close :: Handler),
    close = validated("close", close.close :: Handler),
    plan_sprint = validated("plan_sprint", edits.plan_sprint :: Handler),
    move_dates = validated("move_dates", edits.move_dates :: Handler),
    check_capacity = validated("check_capacity", capacity_reads.check_capacity :: Handler),
    set_capacity = validated("set_capacity", capacity.set_capacity :: Handler),
    workload = validated("workload", capacity_reads.workload :: Handler),
    roadmap = validated("roadmap", roadmap.roadmap :: Handler),
    resolve = validated("resolve", reference.resolve :: Handler),
    report = validated("report", reference.report :: Handler),
}
