-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local json = require("json")
local bulk = require("bulk")
local codec = require("codec")
local schema = require("schema")
local storage = require("storage")
local types = require("types")

local need_int, stored = codec.need_int, codec.stored

local M = {}

-- generation returns the declaration and compiled model a generation held.
function M.generation(db: storage.Executor, board_id: string, generation: integer): ({ pack: types.JsonObject?, compiled: types.Compiled, declaration: types.Declaration, digest: string, class: string, applied_seq: integer, maps: types.StateMaps }?, error?)
    local rows, err = db:query("SELECT * FROM kickside_work_generation WHERE board_id = $1 AND generation = $2", { board_id, generation })
    if err then return nil, errors.wrap(err, "generation read failed") end
    local row: types.Row? = rows and rows[1]
    if not row then return nil, nil end
    local maps, decode_err = stored(row.maps, {} :: types.StateMaps)
    if decode_err then return nil, decode_err end

    local record, decode_err = codec.object(row, { "class", "digest" }, { "applied_seq" }, {})
    if decode_err or not record then return nil, decode_err end

    local declaration, decode_err = stored(row.declaration, {} :: types.Declaration)
    if decode_err then return nil, decode_err end

    local compiled, decode_err = codec.compiled(row.compiled)
    if decode_err then return nil, decode_err end

    local pack, pack_err = stored(row.pack, nil :: types.JsonObject?)
    if pack_err then return nil, pack_err end
    return { pack = pack, compiled = compiled :: types.Compiled, declaration = declaration :: types.Declaration, digest = record.digest :: string,
        class = record.class :: string, applied_seq = record.applied_seq :: integer, maps = maps :: types.StateMaps }, nil
end

function M.process_model(db: storage.Executor, board: types.Board, item: { type: string, process_generation: integer }): (types.Model?, error?)
    local item_type = board.model.item_types[item.type]
    local current = item_type and board.model.processes[item_type.process]
    if current and current.generation == item.process_generation then return board.model, nil end
    local generation, err = M.generation(db, board.board_id, item.process_generation)
    if err then return nil, err end
    if generation then
        local model = schema.model(generation.compiled)
        local held = model.item_types[item.type]
        if held and model.processes[held.process] then return model, nil end
    end
    return nil, errors.new({ kind = errors.INTERNAL, message = "item process generation is missing", details = { code = "process_generation_missing" } })
end

function M.process(db: storage.Executor, board: types.Board, item: { type: string, process_generation: integer }): (types.Process?, error?, types.Model?)
    local model, err = M.process_model(db, board, item)
    if err or not model then return nil, err end
    return model.processes[model.item_types[item.type].process], nil, model
end

function M.field_usage(db: storage.Executor, board_id: string): ({ [integer]: integer }?, error?)
    local usage: { [integer]: integer } = {}
    local rows, err = db:query("SELECT field_id, items FROM kickside_work_field_usage WHERE board_id = $1", { board_id })
    if err then return nil, errors.wrap(err, "field usage read failed") end
    for _, row in ipairs(rows or {}) do
        local items, ierr = need_int(row, "items")
        if ierr or items == nil then return nil, ierr end
        local field_id, ferr = need_int(row, "field_id")
        if ferr or field_id == nil then return nil, ferr end
        usage[field_id] = items
    end
    return usage, nil
end

function M.add_usage(tx: storage.Executor, board_id: string, deltas: { [integer]: integer }, per: integer): (unknown?, error?)
    local rows: { storage.SqlParams } = {}
    local ids: { integer } = {}
    for id, delta in pairs(deltas) do if delta ~= 0 then ids[#ids + 1] = id end end
    table.sort(ids)
    for _, id in ipairs(ids) do rows[#rows + 1] = { board_id, id, deltas[id] } end
    return bulk.insert(tx, "kickside_work_field_usage", { { name = "board_id" }, { name = "field_id" }, { name = "items" } }, rows, per,
        " ON CONFLICT (board_id, field_id) DO UPDATE SET items = kickside_work_field_usage.items + excluded.items")
end

function M.insert_generation(tx: storage.Executor, board: types.Board, event: storage.FoldEvent, declaration: types.Declaration, compiled: string): (unknown?, error?)
    local body = event.body
    local pack = board.pack and { id = board.pack, version = board.pack_version, digest = board.pack_digest, base = board.pack_base } or nil
    return tx:execute([[INSERT INTO kickside_work_generation (board_id, generation, declaration, digest, class, actor, applied_seq, applied_at, maps, compiled, pack)
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11) ON CONFLICT (board_id, generation) DO NOTHING]],
        { board.board_id, board.generation, json.encode(declaration), board.digest, body.class or "", body.actor or "",
            event.seq, body.at or "", json.encode(body.maps or {}), compiled, codec.encode(pack) })
end

return M
