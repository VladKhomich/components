-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- SKU prefixes and text tokens use the same Unicode case folding.
local casefold = require("casefold")
local hash = require("hash")
local text = require("text")
local M = { fold = casefold.fold }
local WORDS, compile_err = text.regexp.compile([[[\p{L}\p{N}][\p{L}\p{M}\p{N}]*]])

local function hex_byte(byte: string): string
    return string.format("%02x", byte:byte())
end

-- Keep every encoded lexeme at most 65 bytes for both text indexes.
local function lexeme(token: string): (string?, error?)
    local ascii = token:match("^[a-z0-9]+$")
    if ascii and #token <= 64 then return "t" .. token, nil end
    if not ascii and #token <= 32 then return "u" .. token:gsub(".", hex_byte), nil end
    local digest, err = hash.sha256(token)
    if err or not digest then return nil, err end
    return "h" .. digest, nil
end

function M.tokens(value: string): ({ string }?, error?)
    if compile_err or not WORDS then return nil, compile_err end
    local tokens: { string } = {}
    local seen: { [string]: boolean } = {}
    local words = WORDS:find_all_string(value) :: { string }
    for _, word in ipairs(words) do
        local folded, err = M.fold(word)
        if err or not folded then return nil, err end
        local token, hash_err = lexeme(folded)
        if hash_err or not token then return nil, hash_err end
        if not seen[token] then
            tokens[#tokens + 1] = token
            seen[token] = true
        end
    end
    return tokens, nil
end

function M.body(value: string): (string?, error?)
    local tokens, err = M.tokens(value)
    if err or not tokens then return nil, err end
    return table.concat(tokens, " "), nil
end

return M
