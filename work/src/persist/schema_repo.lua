-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local codec = require("codec")
local item_index = require("item_index")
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

function M.usage(db: storage.Executor, board_id: string, targets: types.UsageTargets): (types.Usage?, error?)
    local fields, field_err = M.field_usage(db, board_id)
    if field_err or not fields then return nil, field_err end
    local occupied, item_err = item_index.has_items(db, board_id)
    if item_err then return nil, item_err end
    local usage: types.Usage = { fields = fields, items = occupied and 1 or 0, types = {}, links = {}, states = {} }
    for _, id in ipairs(targets.item_types) do
        local present, err = item_index.type_used(db, board_id, id)
        if err then return nil, err end
        if present then usage.types[id] = 1 end
    end
    for _, id in ipairs(targets.links) do
        local rows, err = db:query([[SELECT 1 FROM kickside_work_link WHERE board_id = $1 AND type = $2 ORDER BY from_id LIMIT 1]], { board_id, id })
        if err then return nil, err end
        if rows and #rows > 0 then usage.links[id] = 1 end
    end
    local states, err = item_index.state_usage(db, board_id, targets.states)
    if err or not states then return nil, err end
    usage.states = states
    return usage, nil
end

return M
