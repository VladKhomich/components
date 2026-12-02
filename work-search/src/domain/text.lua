-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local M = { TEXT = "kickside.work.search:text", KEY = "kickside.work.search:key", BOTH = "key_and_text" }
local TEXT, KEY = M.TEXT, M.KEY

function M.configured(scopes: { string }): string?
    local key, text = false, false
    for _, id in ipairs(scopes) do
        key = key or id == KEY
        text = text or id == TEXT
    end
    if text then return key and M.BOTH or TEXT end
    return key and KEY or nil
end

local function text(value: unknown): string
    return type(value) == "string" and value:gsub("%z", " ") or ""
end

function M.key_query(query: string): string?
    local key = query:match("^%s*([a-zA-Z][a-zA-Z0-9]*%-%d+)%s*$")
    return key and key:upper()
end

function M.content(scope: string, key: string, values: { [string]: unknown }?): string
    if scope == KEY or not values then return key end
    return table.concat({ key, text(values.title), text(values.description) }, " ")
end

return M
