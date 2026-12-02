-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Publishes test signals from the realtime binding.
local faults = require("faults")
local process = require("process")

local M = {}

type Notice = { user_id: string?, topic: string?,
    data: { event: string?, component_id: string?, meta: { product_count: number?, generation: number?, status: string?, pending_proposal_count: number? }? }? }
type Result = { success: boolean, error: string? }

function M.notify(args: Notice): (Result?, error?)
    local data = args.data or {}
    local meta = data.meta or {}
    if data.event == "component.meta.changed" and data.component_id and meta.product_count then
        local count = math.tointeger(meta.product_count)
        if count == 1 then
            local fault = faults.take(data.component_id, { meta_refused = true })
            if fault then
                local observed = assert(fault.request)
                assert(process.send(observed.pid, observed.topic, true))
                return nil, errors.new({ kind = errors.UNAVAILABLE, message = "fixture refuses metadata notification" })
            end
        end
        if count and args.user_id then
            local key = data.component_id .. ":" .. args.user_id .. ":" .. tostring(count)
            local fault = faults.take(key, { meta_observed = true })
            if not fault and meta.generation and meta.status then
                local revision = table.concat({ key, math.floor(meta.generation), meta.status }, ":")
                fault = faults.take(revision, { meta_observed = true })
                if not fault and meta.pending_proposal_count then
                    fault = faults.take(revision .. ":" .. tostring(math.floor(meta.pending_proposal_count)), { meta_observed = true })
                end
            end
            if fault then
                local observed = assert(fault.request)
                assert(process.send(observed.pid, observed.topic, { user_id = args.user_id, topic = args.topic }))
            end
        end
    end
    return { success = true }
end

function M.broadcast(): Result
    return { success = false, error = "catalog changes never broadcast to every client" }
end

return M
