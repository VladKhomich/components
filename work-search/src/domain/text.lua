-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local M = { TEXT = "kickside.work.search:text", KEY = "kickside.work.search:key" }
local TEXT, KEY = M.TEXT, M.KEY

function M.configured(scopes: { string }): (string?, error?)
    local scope: string? = nil
    for _, id in ipairs(scopes) do
        if id == KEY or id == TEXT then
            if scope then
                return nil, errors.new({ kind = errors.INVALID, message = "adopt one Work Search scope",
                    details = { code = "search_scope_invalid" } })
            end
            scope = id
        end
    end
    return scope, nil
end

local function text(value: unknown): string
    return type(value) == "string" and value:gsub("%z", " ") or ""
end

function M.key_query(query: string): string?
    local key = query:match("^%s*([a-zA-Z][a-zA-Z0-9]*%-%d+)%s*$")
    return key and key:upper()
end

function M.content(scope: string, key: string, values: { [string]: unknown }?): string
    if scope ~= TEXT or not values then return key end
    return table.concat({ key, text(values.title), text(values.description) }, " ")
end

return M
