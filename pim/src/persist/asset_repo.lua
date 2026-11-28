-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local clock = require("clock")
local time = require("time")
local types = require("types")
local persist_types = require("persist_types")

local failure = require("failure")

local M = {}
function M.reserve(db: persist_types.Executor, catalog: string, id: string, lease: string): (boolean?, error?)
    local _, err = db:execute("INSERT INTO kickside_pim_asset (catalog_id, asset_id, due_at) VALUES ($1,$2,$3)",
        {catalog, id, lease})
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

function M.require_reservation(db: persist_types.Executor, catalog: string, id: string, lease: string): (boolean?, error?)
    local rows, err = db:query([[SELECT 1 FROM kickside_pim_asset
        WHERE catalog_id=$1 AND asset_id=$2 AND adopting=1 AND reaping=0 AND due_at=$3 AND due_at>$4
        AND NOT EXISTS (SELECT 1 FROM kickside_pim_cleanup WHERE catalog_id=$1)]], {catalog, id, lease, clock.now()})
    if err then return nil, failure.coded(err, "internal") end
    if not rows or #rows == 0 then
        return nil, errors.new({kind = errors.CONFLICT, message = "catalog asset reservation is unavailable",
            details = {code = "asset_reservation_unavailable"}})
    end
    return true, nil
end

function M.adopted(db: persist_types.Executor, catalog: string, id: string): (boolean?, error?)
    local result, err = db:execute([[UPDATE kickside_pim_asset SET adopting=0
        WHERE catalog_id=$1 AND asset_id=$2 AND reaping=0 AND adopting=1]], {catalog, id})
    if err then return nil, failure.coded(err, "internal") end
    if tonumber(result.rows_affected) ~= 1 then
        return nil, errors.new({kind = errors.CONFLICT, message = "asset adoption expired", details = {code = "invalid_reference"}})
    end
    return true, nil
end

function M.active(db: persist_types.Executor, catalog: string, id: string): (boolean?, error?)
    local rows, err = db:query([[SELECT 1 FROM kickside_pim_asset
        WHERE catalog_id=$1 AND asset_id=$2 AND reaping=0 AND adopting=0]], {catalog, id})
    if err then return nil, failure.coded(err, "internal") end
    return rows ~= nil and #rows > 0, nil
end

function M.schedule(db: persist_types.Executor, catalog: string, ids: {[string]: boolean}, at: string?): (boolean?, error?)
    local when = at or clock.now()
    for id in pairs(ids) do
        local _, err = db:execute([[UPDATE kickside_pim_asset SET due_at=$1
            WHERE catalog_id=$2 AND asset_id=$3 AND reaping=0 AND NOT EXISTS (
                SELECT 1 FROM kickside_pim_ref WHERE catalog_id=$2 AND kind='asset' AND target=$3)]], {when, catalog, id})
        if err then return nil, failure.coded(err, "internal") end
    end
    return true, nil
end

function M.protect(db: persist_types.Executor, catalog: string, ids: {[string]: boolean}): (boolean?, error?)
    for id in pairs(ids) do
        local _, err = db:execute([[UPDATE kickside_pim_asset SET due_at=NULL
            WHERE catalog_id=$1 AND asset_id=$2 AND due_at IS NOT NULL AND reaping=0]], {catalog, id})
        if err then return nil, failure.coded(err, "internal") end
    end
    return true, nil
end

function M.products(db: persist_types.Executor, catalog: string, product_ids: {string}): ({[string]: boolean}?, error?)
    local found: {[string]: boolean} = {}
    for first = 1, #product_ids, 200 do
        local params: persist_types.SqlParams = {catalog}
        local marks: {string} = {}
        for i = first, math.min(first + 199, #product_ids) do
            params[#params + 1] = product_ids[i]
            marks[#marks + 1] = "$" .. #params
        end
        local rows, err = db:query([[SELECT target FROM kickside_pim_ref
            WHERE catalog_id=$1 AND kind='asset' AND product_id IN (]] .. table.concat(marks, ",") .. ")", params)
        if err then return nil, failure.coded(err, "internal") end
        for _, row in ipairs(rows or {}) do found[row.target :: string] = true end
    end
    return found, nil
end

type Dropped = { rows: integer, more: boolean }

function M.drop_attribute(db: persist_types.Executor, catalog: string, attr: integer, limit: integer): (Dropped?, error?)
    local selected = [[SELECT product_id,ctx,path,kind,target FROM kickside_pim_ref WHERE catalog_id=$1
        AND attribute_id=$2 ORDER BY product_id,ctx,path LIMIT $3]]
    local rows, err = db:query(selected, {catalog, attr, math.max(limit, 1)})
    if err then return nil, failure.coded(err, "internal") end
    local count = #(rows or {})
    if limit == 0 or count == 0 then return { rows = 0, more = count > 0 }, nil end
    local _, delete_err = db:execute([[DELETE FROM kickside_pim_ref WHERE catalog_id=$1 AND attribute_id=$2
        AND (product_id,ctx,path) IN (SELECT product_id,ctx,path FROM (]] .. selected .. ") AS page)", {catalog, attr, limit})
    if delete_err then return nil, failure.coded(delete_err, "internal") end
    local ids: {[string]: boolean} = {}
    for _, row in ipairs(rows or {}) do
        if row.kind == "asset" then ids[row.target :: string] = true end
    end
    local _, schedule_err = M.schedule(db, catalog, ids)
    if schedule_err then return nil, schedule_err end
    return { rows = count, more = count == limit }, nil
end

function M.release(db: persist_types.Executor, catalog: string, release_id: string, links: {[string]: types.LinkTarget}): (boolean?, error?)
    local used: {[string]: boolean} = {}
    for key in pairs(links) do
        local id = key:match("^asset:(.+)$")
        if id then
            local _, err = db:execute([[INSERT INTO kickside_pim_ref
                (catalog_id, product_id, attribute_id, ctx, path, kind, target)
                VALUES ($1,$2,0,'',$3,'asset',$3) ON CONFLICT DO NOTHING]], {catalog, "release:" .. release_id, id})
            if err then return nil, failure.coded(err, "internal") end
            used[id] = true
        end
    end
    return M.protect(db, catalog, used)
end

function M.unpin_release(db: persist_types.Executor, catalog: string, release_id: string): (boolean?, error?)
    local holder = "release:" .. release_id
    local removed, err = db:query("SELECT target FROM kickside_pim_ref WHERE catalog_id=$1 AND product_id=$2", {catalog, holder})
    if err then return nil, failure.coded(err, "internal") end
    if not removed or #removed == 0 then return true, nil end
    local _, delete_err = db:execute("DELETE FROM kickside_pim_ref WHERE catalog_id=$1 AND product_id=$2", {catalog, holder})
    if delete_err then return nil, failure.coded(delete_err, "internal") end
    local ids: {[string]: boolean} = {}
    for _, row in ipairs(removed or {}) do ids[row.target :: string] = true end
    return M.schedule(db, catalog, ids)
end

type Due = {ids: {string}, head: integer?}
function M.due(db: persist_types.Executor, catalog: string, limit: integer, now: string): (Due?, error?)
    local rows, err = db:query([[SELECT a.asset_id, c.applied_seq FROM kickside_pim_asset AS a
        JOIN kickside_pim_catalog AS c ON c.catalog_id=a.catalog_id
        WHERE a.catalog_id=$1 AND a.reaping=0 AND a.due_at IS NOT NULL AND a.due_at <= $2
        ORDER BY a.due_at, a.asset_id LIMIT $3]], {catalog, now, limit})
    if err then return nil, failure.coded(err, "internal") end
    local ids: {string} = {}
    for _, row in ipairs(rows or {}) do ids[#ids + 1] = row.asset_id :: string end
    local head = rows and rows[1] and math.tointeger(tonumber(rows[1].applied_seq)) or nil
    return {ids = ids, head = head}, nil
end

function M.deadline(db: persist_types.Executor, catalog: string, now: string): (integer?, error?)
    local rows, err = db:query([[SELECT due_at FROM kickside_pim_asset
        WHERE catalog_id=$1 AND reaping=0 AND due_at IS NOT NULL AND due_at > $2
        ORDER BY due_at,asset_id LIMIT 1]], {catalog, now})
    if err then return nil, failure.coded(err, "internal") end
    if not rows or not rows[1] then return nil, nil end
    local at, parse_err = time.parse(time.RFC3339, rows[1].due_at :: string)
    if parse_err or not at then return nil, failure.corrupt("asset deadline is malformed") end
    return at:unix_nano() // 1000000, nil
end

function M.fence(db: persist_types.Executor, catalog: string, ids: {string}): (boolean?, error?)
    for _, id in ipairs(ids) do
        local _, err = db:execute([[UPDATE kickside_pim_asset SET reaping=1 WHERE catalog_id=$1 AND asset_id=$2
            AND due_at IS NOT NULL AND reaping=0 AND NOT EXISTS (
                SELECT 1 FROM kickside_pim_ref WHERE catalog_id=$1 AND kind='asset' AND target=$2)]], {catalog, id})
        if err then return nil, failure.coded(err, "internal") end
    end
    return true, nil
end

function M.collectable(db: persist_types.Executor, catalog: string, limit: integer, teardown: boolean?): ({persist_types.Row}?, error?)
    local statement = [[SELECT asset_id FROM kickside_pim_asset WHERE catalog_id=$1 AND reaping=1
        ORDER BY asset_id LIMIT $2]]
    if teardown then
        statement = [[SELECT asset_id,due_at,adopting FROM kickside_pim_asset
            WHERE catalog_id=$1 ORDER BY asset_id LIMIT $2]]
    end
    local rows, err = db:query(statement, {catalog, limit})
    if err then return nil, failure.coded(err, "internal") end
    return rows or {}, nil
end

function M.forget(db: persist_types.Executor, catalog: string, id: string): (boolean?, error?)
    local _, err = db:execute("DELETE FROM kickside_pim_asset WHERE catalog_id=$1 AND asset_id=$2", {catalog, id})
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

return M
