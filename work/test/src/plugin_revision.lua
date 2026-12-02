-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local json = require("json")
local registry = require("registry")

type Map = { [string]: unknown }
local M = {}

function M.revise(id: string, update: (Map) -> (), keep_binding: boolean?): registry.Entry
    local original = assert(registry.get(id))
    local binding = assert(registry.get(id))
    local client = assert(assert(contract.get("kickside.work:plugin")):open(id))
    local description = assert(client:describe(table.create(0, 1))) :: Map
    update(description)

    local handler = binding.data.contracts[1].methods.describe
    local source = 'local json = require("json")\nreturn { describe = function() return json.decode('
        .. string.format("%q", json.encode(description)) .. ') end }'
    local changes = assert(registry.snapshot()):changes()
    if keep_binding then
        local previous = assert(registry.get(handler))
        local updated = assert(registry.get(handler))
        updated.data = { source = source, method = "describe", modules = { "json" } }
        changes:update(updated)
        assert(changes:apply())
        return previous
    end
    local replacement = handler .. "_revised"
    if handler:match("_revised$") then replacement = handler .. "_again" end
    binding.data.contracts[1].methods.describe = replacement
    local entry: registry.Entry = { id = replacement, kind = "function.lua", meta = {},
        data = { source = source, method = "describe", modules = { "json" } } }
    if registry.get(replacement) then changes:update(entry) else changes:create(entry) end
    changes:update(binding)
    assert(changes:apply())
    return original
end

return M
