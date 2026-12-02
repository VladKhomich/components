-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local catalog = require("catalog")
local contract = require("contract")
local failure = require("failure")
local local_types = require("local_types")
local types = require("types")

local M = {}
local CONTRACT = "kickside.work:transition_preparer"

function M.open(id: string): (local_types.PreparerClient?, error?)
    local definition, err = contract.get(CONTRACT)
    if not definition then return nil, err end
    local client, open_err = definition:open(id)
    if not client then return nil, open_err end
    return (client :: unknown) :: local_types.PreparerClient, nil
end

function M.owner(compiled: types.Compiled, id: string): (string?, error?)
    local namespace = id:match("^([^:]+):")
    for _, active in ipairs(compiled.plugins or {}) do
        if active.use:match("^([^:]+):") == namespace then
            local plugin, err = catalog.load(active.use)
            if not plugin then return nil, err end
            for _, binding in ipairs(plugin.preparers) do
                if binding == id then return plugin.id, nil end
            end
        end
    end
    return nil, failure.invalid("transition preparer requires its declared plugin", { code = "plugin_seam_unowned" })
end

function M.validate(compiled: types.Compiled): error?
    local seen: { [string]: boolean } = {}
    for _, process in ipairs(compiled.processes) do
        for _, transition in ipairs(process.transitions) do
            local id = transition.preparer
            if id and not seen[id] then
                local _, err = M.owner(compiled, id)
                if err then return err end
                local _, open_err = M.open(id)
                if open_err then return open_err end
                seen[id] = true
            end
        end
    end
    return nil
end

return M
