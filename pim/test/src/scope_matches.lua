-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local types = require("types")

local M = {}
local OPS = { eq = "=", lt = "<", lte = "<=", gt = ">", gte = ">=" }

function M.page(source: string, fields: { [string]: string }, request: types.ScopeMatchRequest): (types.ScopeMatchResult?, error?)
    local db, err = sql.get("app:db")
    if not db then return nil, err end
    local key = db:type() == sql.type.POSTGRES and 'product_id COLLATE "C"' or "product_id COLLATE BINARY"
    local query = sql.builder.select("DISTINCT " .. key .. " AS product_id"):from(source):where("catalog_id = ?", request.catalog_id)
    if request.after then query = query:where(key .. " > ?", request.after) end
    for name, params in pairs(request.params) do
        local column = assert(fields[name])
        for op, value in pairs(params) do
            if op == "in" then
                local list = value :: { unknown }
                local marks = string.rep("?, ", #list - 1) .. "?"
                query = query:where(column .. " IN (" .. marks .. ")", table.unpack(list))
            else
                query = query:where(column .. " " .. assert(OPS[op]) .. " ?", value)
            end
        end
    end
    local statement, params = query:order_by(key):limit(request.limit + 1):placeholder_format(sql.builder.dollar):to_sql()
    local rows, query_err = db:query(statement, params)
    local _, release_err = db:release()
    if query_err or not rows then return nil, query_err end
    if release_err then return nil, release_err end
    local ids: { string } = {}
    for i = 1, math.min(#rows, request.limit) do ids[i] = rows[i].product_id :: string end
    return { ids = ids, after = #rows > request.limit and ids[#ids] or nil }, nil
end

function M.stock(request: types.ScopeMatchRequest): (types.ScopeMatchResult?, error?)
    assert(request.stamp.as_of > 0 and request.stamp.generation > 0)
    return M.page("pim_test_stock", { location = "location_id", available = "available" }, request)
end

function M.missing(): (types.ScopeMatchResult?, error?)
    return nil, errors.new({ kind = errors.UNAVAILABLE, message = "the stock replica is unavailable",
        details = { code = "scope_data_unavailable" } })
end

function M.wrong_column(request: types.ScopeMatchRequest): (types.ScopeMatchResult?, error?)
    return M.page("pim_test_stock", { shelf = "shelf_number" }, request)
end

function M.probe(request: types.ScopeMatchRequest): (types.ScopeMatchResult?, error?)
    return M.page("rt_stock", { available = "available" }, request)
end

return M
