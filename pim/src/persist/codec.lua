-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local narrow = require("narrow")
local persist_types = require("persist_types")
local persisted_json = require("persisted_json")
local error_envelope = require("error_envelope")
local failure = require("failure")

local M = {}

-- need and need_int return corrupt-row errors through the caller's cleanup path.
local function need(row: persist_types.Row, column: string): (string?, error?)
    local v = row[column]
    if type(v) ~= "string" then return nil, failure.corrupt("PIM row lacks " .. column, column) end
    return v, nil
end
local function need_int(row: persist_types.Row, column: string): (integer?, error?)
    local v = narrow.int(row[column])
    if v == nil then return nil, failure.corrupt("PIM row lacks " .. column, column) end
    return v, nil
end
M.need = need
M.need_int = need_int

-- decode_row checks required columns and decodes JSON once before constructing a domain value.
function M.decode_row(row: persist_types.Row, fields: { [string]: string }): (persist_types.Row?, error?)
    local out: persist_types.Row = {}
    for k, v in pairs(row) do out[k] = v end
    for name, kind in pairs(fields) do
        local value: unknown
        local err: error?
        if kind == "text" then value, err = need(row, name)
        elseif kind == "int" then value, err = need_int(row, name)
        else
            value, err = persisted_json.decode_table(row[name], name, kind == "json?")
            if err then err = error_envelope.wrap(err, "persisted row decode", { code = "row_corrupt" }) end
        end
        if err then return nil, err end
        out[name] = value
    end
    return out, nil
end

function M.count(rows: { persist_types.Row }?, err: error?, context: string): (integer?, error?)
    if err then return nil, failure.coded(errors.wrap(err, context), "internal") end
    if not rows or not rows[1] then return nil, failure.corrupt("count returned no row", "n") end
    return need_int(rows[1], "n")
end

return M
