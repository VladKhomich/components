-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")

local M = {}

local function invalid(message: string): error
    return errors.new({ kind = errors.INVALID, message = message, details = { code = "invalid_query" } })
end

function M.spec(t: types.GeneratedTable, resolve: types.Resolver, order: { types.Sort }, groups: { string }?,
    measures: { types.Measure }?): (types.QueryColumns?, error?)
    local spec: types.QueryColumns = { sorts = {}, groups = {}, required = false }
    for i, sort in ipairs(order) do
        local target, err = resolve(sort.field, sort.ctx)
        if err or not target then return nil, err or invalid("unknown sort field") end
        if target.set then return nil, invalid(sort.field .. " holds several values and cannot sort") end
        spec.sorts[i] = { column = (target.order or target).column, descending = sort.dir == "desc" }
    end
    if #spec.sorts == 1 then
        for _, column in ipairs(t.system) do
            if column.name == spec.sorts[1].column then
                spec.required = true
                break
            end
        end
    end
    for i, field in ipairs(groups or {}) do
        local target, err = resolve(field)
        if err or not target then return nil, err or invalid("unknown group field") end
        if target.set then return nil, invalid(field .. " holds several values and cannot group") end
        spec.groups[i] = target.column
    end
    if measures then
        local columns: { types.MeasureColumn } = {}
        for i, measure in ipairs(measures) do
            local target, err = resolve(measure.field)
            if err or not target then return nil, err or invalid("unknown measure field") end
            local form = target.shape.form
            if target.set or measure.field == "key" or (form ~= "int" and form ~= "dec") then
                return nil, invalid("sum requires an indexed scalar int or dec field")
            end
            local decimal_key = form == "dec" and target.kind == "key"
            local scale = decimal_key and 12 or (target.kind == "number" and target.shape.config.scale or 0)
            columns[i] = { id = measure.id, column = target.column, scale = scale, decimal_key = decimal_key }
        end
        spec.measures = columns
    end
    return spec, nil
end

-- A group walk needs an index covering both the group key and the item id.
function M.group_index(t: types.GeneratedTable, column: string, live_only: boolean?): ("column" | "life")?
    for _, field in ipairs(t.layout.columns) do
        if field.column == column then return "column" end
    end
    for _, index in ipairs(t.indexes) do
        if index[1] == column and index[2] == "item_id" then return "column" end
        if live_only and index[1] == "life" and index[2] == column and index[3] == "item_id" then return "life" end
    end
    return nil
end

return M
