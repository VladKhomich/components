-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local clock = require("clock")
local codec = require("codec")
local failure = require("failure")
local persist_types = require("persist_types")
local sql = require("sql")
local types = require("types")
local values = require("values")

type Position = { phase: string, file: integer, offset: integer, after: string }
type Mapping = { old_id: string, sku: string, refs: { types.ExportedValue } }
type Checkpoint = { mappings: { Mapping }, next: Position }
type SchemaCommand = Checkpoint & { method: "schema", request: types.SchemaRequest }
type ItemsCommand = Checkpoint & { method: "items", request: types.ApplyRequest }
type Advance = Checkpoint & { method: "advance", request: {} | types.ApplyRequest }
type Frozen = SchemaCommand | ItemsCommand | Advance
type Work = {
    catalog_id: string, request_id: string, storage_id: string, path: string,
    identity: types.JsonObject, position: Position, batch: Frozen?, job_id: string, done: integer,
}

type MapRow = { old_id: string, new_id: string, refs: { types.ExportedValue } }

local M = { Position = Position, Mapping = Mapping, Frozen = Frozen, Work = Work }

function M.get(tx:persist_types.Executor,catalog_id:string,lock:string?): (Work?,error?)
    local rows,err=tx:query("SELECT * FROM kickside_pim_import_work WHERE catalog_id=$1"..(lock=="postgres" and " FOR UPDATE" or ""),{catalog_id})
    if err then return nil, failure.coded(err, "internal") end
    if not rows or not rows[1] then return nil, nil end
    local row,derr=codec.decode_row(rows[1],{catalog_id="text",request_id="text",storage_id="text",path="text",identity="json",position="json",batch="json?",job_id="text",done="int"})
    if derr or not row then return nil, derr end
    local batch = row.batch :: { method: unknown, request: unknown, mappings: unknown, next: unknown }?
    if batch then
        if type(batch.request) ~= "table" or type(batch.mappings) ~= "table" or type(batch.next) ~= "table"
            or (batch.method ~= "schema" and batch.method ~= "items" and batch.method ~= "advance") then
            return nil, failure.corrupt("invalid frozen import command", "batch")
        end
        local request = batch.request :: { declaration: unknown, items: unknown }
        if (batch.method == "schema" and type(request.declaration) ~= "table")
            or (batch.method == "items" and type(request.items) ~= "table") then
            return nil, failure.corrupt("invalid frozen import request", "batch")
        end
    end
    return row :: Work, nil
end
function M.insert(tx: persist_types.Executor, work: Work): (boolean?, error?)
    local _, err = tx:execute([[INSERT INTO kickside_pim_import_work
        (catalog_id, request_id, storage_id, path, identity, position, batch, job_id, done)
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)]],
        { work.catalog_id, work.request_id, work.storage_id, work.path, values.canonical(work.identity),
            values.canonical(work.position), work.batch and values.canonical(work.batch) or sql.NULL, work.job_id, work.done })
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

function M.freeze(tx: persist_types.Executor, catalog_id: string, batch: Frozen): (boolean?, error?)
    local _, err = tx:execute("UPDATE kickside_pim_import_work SET batch = $1 WHERE catalog_id = $2",
        { values.canonical(batch), catalog_id })
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

function M.advance(tx: persist_types.Executor, catalog_id: string, position: Position): (boolean?, error?)
    local done = position.phase == "done"
    local _, err = tx:execute([[UPDATE kickside_pim_import_work SET position = $1, batch = NULL, done = $2, completed_at = $3
        WHERE catalog_id = $4]], { values.canonical(position), done and 1 or 0, done and clock.now() or sql.NULL, catalog_id })
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

function M.map_insert(tx: persist_types.Executor, catalog_id: string, mapping: Mapping, new_id: string): (boolean?, error?)
    local _, err = tx:execute([[INSERT INTO kickside_pim_import_map (catalog_id, old_id, new_id, sku, refs) VALUES ($1, $2, $3, $4, $5)
        ON CONFLICT (catalog_id, old_id) DO NOTHING]], { catalog_id, mapping.old_id, new_id, mapping.sku, values.canonical(mapping.refs) })
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

function M.map_page(ex: persist_types.Executor, catalog_id: string, after: string, limit: integer): ({ MapRow }?, error?)
    local rows, err = ex:query([[SELECT old_id, new_id, refs FROM kickside_pim_import_map
        WHERE catalog_id = $1 AND old_id > $2 ORDER BY old_id LIMIT $3]], { catalog_id, after, limit })
    if err then return nil, failure.coded(err, "internal") end
    local page: { MapRow } = {}
    for _, row in ipairs(rows or {}) do
        local decoded, decode_err = codec.decode_row(row, { old_id = "text", new_id = "text", refs = "json" })
        if decode_err or not decoded then return nil, decode_err end
        page[#page + 1] = { old_id = decoded.old_id :: string, new_id = decoded.new_id :: string,
            refs = decoded.refs :: { types.ExportedValue } }
    end
    return page, nil
end

function M.map_target(ex: persist_types.Executor, catalog_id: string, old_id: string): (string?, error?)
    local rows, err = ex:query("SELECT new_id FROM kickside_pim_import_map WHERE catalog_id = $1 AND old_id = $2", { catalog_id, old_id })
    if err then return nil, failure.coded(err, "internal") end
    local row = rows and rows[1]
    if not row then return nil, nil end
    return codec.need(row, "new_id")
end

function M.map_all(ex: persist_types.Executor, catalog_id: string): ({ [string]: string }?, error?)
    local rows, err = ex:query("SELECT old_id, new_id FROM kickside_pim_import_map WHERE catalog_id = $1 ORDER BY old_id", { catalog_id })
    if err then return nil, failure.coded(err, "internal") end
    local ids: { [string]: string } = {}
    for _, row in ipairs(rows or {}) do
        local decoded, decode_err = codec.decode_row(row, { old_id = "text", new_id = "text" })
        if decode_err or not decoded then return nil, decode_err end
        ids[decoded.old_id :: string] = decoded.new_id :: string
    end
    return ids, nil
end

return M
