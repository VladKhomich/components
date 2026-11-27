-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local scopes = require("scopes")
local domain = require("domain")
local types = require("types")

local OPS = { eq = "=", lt = "<", lte = "<=", gt = ">", gte = ">=" }

local function invalid(message: string): error
    return errors.new({ details = { code = "invalid_query" }, kind = errors.INVALID, message = message })
end

local function marks(n: integer): string
    local out: { string } = {}
    for i = 1, n do out[i] = "?" end
    return table.concat(out, ", ")
end

-- Probe the plugin's item index while walking the ordered Work page.
-- OFFSET 0 keeps PostgreSQL from flattening EXISTS into a join that can
-- scan the whole plugin scope. SQLite requires LIMIT when using OFFSET.
local function scope_predicate(r: domain.Reader, dialect: string, sq: types.AdmittedScope): (string?, { unknown }?, error?)
    local scope = sq.scope
    local item = dialect == sql.type.POSTGRES and 'i.item_id COLLATE "default"' or "i.item_id"
    local parts: { string } = { "s." .. scope.board_column .. " = ?", "s." .. scope.item_column .. " = " .. item }
    local args: { unknown } = { r.board_id }
    local names: { string } = {}
    for name in pairs(sq.where or {}) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local f = scope.filters[name]
        if not f then return nil, nil, invalid("scope " .. scope.id .. " has no filter " .. tostring(name)) end
        local ops = sq.where[name]
        if type(ops) ~= "table" then return nil, nil, invalid("scope filter " .. name .. " takes { op = value }") end
        local op_names: { string } = {}
        for op in pairs(ops) do op_names[#op_names + 1] = op end
        table.sort(op_names)
        for _, op in ipairs(op_names) do
            if not f.ops[op] then return nil, nil, invalid("scope filter " .. name .. " does not take " .. tostring(op)) end
            local raw = ops[op]
            local list: { unknown }
            if op == "in" then
                list = type(raw) == "table" and raw :: { unknown } or {}
            else
                list = { raw }
            end
            if #list == 0 then return nil, nil, invalid("scope filter " .. name .. " " .. op .. " needs a value") end
            for _, item in ipairs(list) do
                local v = scopes.value(f, item)
                if v == nil then return nil, nil, invalid("scope filter " .. name .. " takes " .. f.type .. " values") end
                args[#args + 1] = v
            end
            if op == "in" then
                parts[#parts + 1] = "s." .. f.column .. " IN (" .. marks(#list) .. ")"
            else
                parts[#parts + 1] = "s." .. f.column .. " " .. OPS[op] .. " ?"
            end
        end
    end
    return "EXISTS (SELECT 1 FROM " .. scope.table .. " s WHERE " .. table.concat(parts, " AND ") .. " LIMIT 1 OFFSET 0)",
        args, nil
end

return { scope_predicate = scope_predicate }
