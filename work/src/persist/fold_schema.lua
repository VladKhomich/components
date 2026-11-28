-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Fold of schema generations: the board row, its generation, key prefixes and the follow migration demand.
local storage_types = require("storage_types")
local json = require("json")
local sql = require("sql")
local consts = require("consts")
local job_repo = require("job_repo")
local board_repo = require("board_repo")
local schema_repo = require("schema_repo")
local rollup = require("rollup")
local fold_rollup = require("fold_rollup")
local schema = require("schema")
local item_repo = require("item_repo")
local codec = require("codec")
local types = require("types")
local fold_batch = require("fold_batch")

local generated = require("generated")
local values = require("values")
local tables = require("tables")
local index_rows = require("index_rows")

local plugin_rows = require("plugin_rows")
local M = {}

function M.apply_schema(tx: sql.Transaction, dialect: string, board: types.Board?, board_id: string, event: storage_types.FoldEvent, batch: storage_types.FoldBatch, result: storage_types.FoldResult): (types.Board?, error?)
    local body = event.body
    local compiled = body.compiled
    local declaration = body.declaration
    if not compiled or not declaration or not body.generation or not body.digest then return nil, codec.corrupt("schema event is incomplete") end
    local previous = board and board.compiled
    local needs_recompute, recompute_err = rollup.changed(previous, compiled)
    if recompute_err then return nil, recompute_err end
    local before = board and board.layout or nil
    local after = tables.layout(compiled)
    local lerr: error?
    if not before then lerr = generated.create(tx, dialect, generated.spec(board_id, after))
    elseif not values.equal(before, after) then lerr = generated.alter(tx, dialect, generated.spec(board_id, after), before) end
    if lerr then return nil, lerr end
    local needs_reindex = not before or not previous or tables.signature(previous) ~= tables.signature(compiled)
    local at = body.at or ""
    local err: error?
    local _
    local encoded = json.encode(compiled)
    if not board then
        _, err = board_repo.insert(tx, board_id, compiled.key_prefix, body.generation, encoded, body.digest, at)
        if err then return nil, errors.wrap(err, "board insert failed") end
        board = { schema_version = 1, board_id = board_id, key_prefix = compiled.key_prefix, generation = body.generation, compiled = compiled,
            model = schema.model(compiled), digest = body.digest, applied_seq = 0, counter = 0, tombstone_floor_seq = 0 }
    else
        _, err = board_repo.update_schema(tx, board_id, compiled.key_prefix, body.generation, encoded, body.digest, at)
        if err then return nil, errors.wrap(err, "board update failed") end
        board.key_prefix = compiled.key_prefix
        board.schema_version = board.schema_version + 1
        board.generation = body.generation
        board.compiled = compiled
        board.model = schema.model(compiled)
        board.digest = body.digest
    end
    if body.pack then
        board.pack = body.pack.id :: string
        board.pack_version = body.pack.version :: string
        board.pack_digest = body.pack.digest :: string
        board.pack_base = body.pack.base :: types.JsonObject
        _, err = board_repo.set_pack(tx, board)
        if err then return nil, err end
    end
    _, err = board_repo.set_layout(tx, board_id, after)
    if err then return nil, err end
    local pending, perr = job_repo.state(tx, board_id, "reindex", true)
    if perr then return nil, perr end
    if needs_reindex or #(pending or {}) > 0 then
        err = fold_batch.flush(tx, batch)
        if err then return nil, err end
        local count, cerr = item_repo.count(tx, board_id)
        if cerr then return nil, cerr end
        if count and count > 0 then
            local fields = tables.unbuilt(previous, compiled)
            if compiled.visibility then fields[#fields + 1] = compiled.visibility.field end
            local seen: { [string]: boolean } = {}
            for _, code in ipairs(fields) do seen[code] = true end
            for _, row in ipairs(pending or {}) do
                local state, decode_err = codec.stored(row.key, {} :: types.JsonObject)
                if decode_err or not state then return nil, decode_err end
                for _, code in ipairs((state.fields or {}) :: { string }) do
                    if not seen[code] then fields[#fields + 1] = code; seen[code] = true end
                end
            end
            err = index_rows.demand(tx, dialect, board, result, fields, batch.trace_context)
            if err then return nil, err end
        end
    end
    board.layout = after
    local claim_version = math.tointeger(body.claim_version)
    if claim_version then
        _, err = board_repo.claim_prefix(tx, compiled.key_prefix, board_id, event.seq, claim_version)
        if err then return nil, errors.wrap(err, "prefix insert failed") end
    end
    _, err = schema_repo.insert_generation(tx, board, event, declaration, encoded)
    if err then return nil, errors.wrap(err, "generation insert failed") end
    fold_batch.record(batch, board_id, event, "schema", "schema", nil, nil, { generation = body.generation, class = body.class })
    batch.rows = batch.rows + 1
    if body.migrates then
        result.migration_job, err = job_repo.demand(tx, dialect, board_id, "migration", consts.MIGRATION_JOB, board_id, batch.trace_context)
        if err then return nil, errors.wrap(err, "migration demand failed") end
    end
    local recompute, pending_err = job_repo.state(tx, board_id, "recompute", true)
    if pending_err then return nil, pending_err end
    if needs_recompute or #(recompute or {}) > 0 then
        err = fold_batch.flush(tx, batch)
        if err then return nil, err end
        local count, cerr = item_repo.count(tx, board_id)
        if cerr then return nil, cerr end
        if count and count > 0 then
            err = fold_rollup.demand(tx, dialect, board, result, batch.trace_context)
            if err then return nil, err end
        end
    end
    local _, plugin_err = plugin_rows.sync(tx, board_id, compiled, event.seq, body.plugin_configs)
    if plugin_err then return nil, plugin_err end
    result.plugin_job, plugin_err = plugin_rows.enroll(tx, dialect, board_id)
    if plugin_err then return nil, plugin_err end
    return board, nil
end

return M
