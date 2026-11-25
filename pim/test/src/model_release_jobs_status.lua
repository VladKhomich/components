-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local jobs = require("jobs")

return {
    get_job_statuses_tx = function(ex, ids)
        return jobs.get_job_statuses_tx(ex.transaction, ids)
    end,
}
