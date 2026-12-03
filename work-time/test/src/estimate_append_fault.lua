-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local store = require("store")

local function append(input)
    local first = input.events and input.events[1]
    if first and first.type == "kickside.work.time.events:time.over_estimate" then
        local faults = assert(store.get("app:estimate_append_faults"))
        local armed, read_err = faults:get(input.thread_id)
        if armed then assert(faults:delete(input.thread_id)) end
        faults:release()
        assert(not read_err or errors.is(read_err, errors.NOT_FOUND), tostring(read_err))
        if armed then
            return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "fixture refused estimate append" })
        end
    end
    local threads = assert(assert(contract.get("kickside.core:threads")):open("app:estimate_append_native"))
    return threads:append_events(input)
end

return { append = append }
