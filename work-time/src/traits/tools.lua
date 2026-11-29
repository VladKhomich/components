-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")
local M = {}

type Body = { [string]: unknown }

local function invoke(method: string, input: unknown): (unknown, error?)
    local out, err = client.call(method, input :: Body)
    if err or not out then return nil, err end
    local result = out :: { [string]: unknown }
    result.success = true
    return result, nil
end

function M.create(input: unknown): (unknown, error?) return invoke("create", input) end
function M.edit(input: unknown): (unknown, error?) return invoke("edit", input) end
function M.delete(input: unknown): (unknown, error?) return invoke("delete", input) end
function M.list(input: unknown): (unknown, error?) return invoke("list", input) end
function M.totals(input: unknown): (unknown, error?) return invoke("totals", input) end

return M
