-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0

local M = {}

function M.numeric_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        manifest = "app:numeric_plugin_custody",
        capabilities = {
            schema = {
                template = {
                    fields = {
                        {
                            code = "plugin_priority",
                            ["type"] = "option",
                            options = { { id = "normal", order = 1 } },
                        },
                    },
                    item_types = { { id = "task", fields = { "plugin_priority" } } },
                    processes = {
                        {
                            id = "plugin_review",
                            initial = "review",
                            states = {
                                {
                                    id = "review",
                                    category = "started",
                                    kind = "gate",
                                    release_when = { approvals = { min = 1, from = { group = "kickside.security.groups:members" } } },
                                },
                            },
                            transitions = {},
                        },
                    },
                },
            },
        },
    }
end

return M
