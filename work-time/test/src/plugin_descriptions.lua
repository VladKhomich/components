-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0

local M = {}

function M.time_test_scope_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:time_test_scope_attachment",
        manifest = "app:time_test_scope_plugin_custody",
        capabilities = { seams = { "app:time_test_scope" } },
    }
end

return M
