-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")
local steps = require("steps")
type Status = steps.Map & { status: string }
local function finished(h: fixture.Handle, operation: steps.Map): Status
    steps.wait_for_job(operation.job_id :: string, true)
    return steps.call(h, "bulk_status", { bulk_id = operation.bulk_id }) :: Status
end
return { finished = finished }
