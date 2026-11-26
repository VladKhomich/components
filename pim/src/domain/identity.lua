-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local failure = require("failure")
local hash = require("hash")

local M = {}

local function uuid_from_key(key: string): (string?, error?)
    local digest, err = hash.sha256(key)
    if err then return nil, failure.coded(err, "internal") end
    if not digest then return nil, failure.corrupt("identity hash returned nothing") end
    local hex = tostring(digest):gsub("[^a-fA-F0-9]", ""):lower():sub(1, 32)
    hex = hex:sub(1, 12) .. "5" .. hex:sub(14, 16) .. "8" .. hex:sub(18)
    return table.concat({ hex:sub(1, 8), hex:sub(9, 12), hex:sub(13, 16), hex:sub(17, 20), hex:sub(21, 32) }, "-"), nil
end

function M.catalog_id(actor_id: string, key: string): (string?, error?)
    return uuid_from_key("kickside.pim.create.v1\0" .. actor_id .. "\0" .. key)
end

function M.attachment_id(catalog_id: string, plugin: string, generation: integer): (string?, error?)
    return uuid_from_key("kickside.pim.plugin.attachment\0" .. plugin .. "\0" .. catalog_id .. "\0" .. generation)
end

return M
