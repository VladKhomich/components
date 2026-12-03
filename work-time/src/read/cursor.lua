-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local base64 = require("base64")
local canonical_json = require("canonical_json")
local crypto = require("crypto")
local env = require("env")
local secret_cipher = require("secret_cipher")
local json = require("json")
local board = require("board")
local dates = require("dates")
local types = require("types")
local M = {}

local function unavailable(): error
    return errors.new({ kind = errors.UNAVAILABLE, message = "Time continuation positions are unavailable",
        details = { code = "cursor_unavailable" } })
end

local function invalid(): error
    return errors.new({ kind = errors.INVALID, message = "Time continuation position is invalid",
        details = { code = "invalid_query" } })
end

local function key(): (string?, error?)
    local variable, err = env.get("kickside.work.time:encryption_key_variable")
    if err or not variable then return nil, unavailable() end
    local secret, key_err = secret_cipher.load_key(variable)
    if key_err or not secret then return nil, unavailable() end
    return secret, nil
end

function M.context(ctx: board.Context, query: types.Request, mode: string): (string?, error?)
    return canonical_json.encode({
        surface = "kickside.work.time", mode = mode, board = ctx.board_id, attachment = ctx.attachment_id,
        person_id = ctx.person_id, generation = ctx.generation, access = ctx.access, visibility = ctx.settings.entry_visibility,
        item = query.item, from = query.from, to = query.to, person = query.person, sprint = query.sprint, group_by = query.group_by,
        sort = mode == "list" and query.sort == "newest" and query.sort or nil,
        hierarchy_seq = mode == "subtree" and ctx.as_of or nil,
    })
end

function M.open(position: string?, context: string): (types.Row?, error?)
    if not position then return {}, nil end
    local secret, err = key()
    if not secret then return nil, err end
    local ciphertext, decode_err = base64.decode(position)
    if decode_err or not ciphertext then return nil, invalid() end
    local value, decrypt_err = crypto.decrypt.aes(ciphertext, secret, context)
    if decrypt_err or not value then return nil, invalid() end
    local decoded, json_err = json.decode(value)
    if json_err or type(decoded) ~= "table" then return nil, invalid() end
    if decoded.day ~= nil and dates.calendar_date(decoded.day) then return nil, invalid() end
    return decoded :: types.Row, nil
end

function M.seal(position: types.Row, context: string): (string?, error?)
    local secret, err = key()
    if not secret then return nil, err end
    local value, json_err = json.encode(position)
    if json_err or not value then return nil, json_err end
    local ciphertext, encrypt_err = crypto.encrypt.aes(value, secret, context)
    if encrypt_err or not ciphertext then return nil, unavailable() end
    return base64.encode(ciphertext), nil
end

return M
