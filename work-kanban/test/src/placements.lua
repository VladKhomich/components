-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local function search(): { [string]: unknown }
    return { interface_version = 1, manifest = "test.kanban:search_custody", attachment = "test.kanban:attachment",
        capabilities = { requires = { "kickside.work.search:plugin" } },
        placements = { { id = "test.kanban:search_panel", kind = "panel", title = "Search fixture",
            tag = "test-kanban-search", target = "board:search" } } }
end

local function time(): { [string]: unknown }
    return { interface_version = 1, manifest = "test.kanban:time_custody", attachment = "test.kanban:attachment",
        capabilities = { requires = { "kickside.work.time:plugin" } },
        placements = { { id = "test.kanban:logged_time", kind = "filter", title = "Logged time",
            target = "scope:kickside.work.time:logged_time" } } }
end

return { search = search, time = time }
