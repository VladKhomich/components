-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local hash = require("hash")
local types = require("types")
local M = {}
local SYSTEM: { [string]: string } = { id = "item_id", type = "type", state = "state", category = "category", parent = "parent_id", rank = "rank",
    number = "number", life = "life", created_seq = "created_seq", updated_seq = "updated_seq", created_at = "created_at", updated_at = "updated_at" }

function M.system_column(code: string): string?
    return SYSTEM[code]
end

function M.builtin_column(code: string): boolean
    return SYSTEM[code] ~= nil or code == "key" or code == "path_under"
end

function M.field_id(code: string): integer?
    local id = code:match("^@field:(%d+)$")
    return id and math.tointeger(tonumber(id)) or nil
end

function M.uuid(text: string): (string?, error?)
    local digest, err = hash.sha256(text)
    if err then return nil, err end
    local hex = tostring(digest):sub(1, 32)
    hex = hex:sub(1, 12) .. "5" .. hex:sub(14, 16) .. "8" .. hex:sub(18)
    return table.concat({ hex:sub(1, 8), hex:sub(9, 12), hex:sub(13, 16), hex:sub(17, 20), hex:sub(21, 32) }, "-"), nil
end
function M.resource(board_id: string, kind: string, id: string): (string?, error?)
    return M.uuid("kickside.work.pack.v1\0" .. board_id .. "\0" .. kind .. "\0" .. id)
end

-- key_of renders the key of the item numbered number on a board holding prefix.
function M.key_of(prefix: string, number: integer): string
    return prefix .. "-" .. number
end

-- parse_key splits a key into its prefix and item number.
function M.parse_key(key: string): (string?, integer?)
    local prefix, digits = key:match("^([A-Z][A-Z0-9]*)%-(%d+)$")
    if not prefix or not digits then return nil, nil end
    return prefix, math.tointeger(tonumber(digits))
end

function M.link_endpoints(board_id: string, from: string, target: types.Target, symmetric: boolean): (string, string, string)
    if symmetric and target.board == board_id and target.item < from then
        return target.item, target.board, from
    end
    return from, target.board, target.item
end

return M
