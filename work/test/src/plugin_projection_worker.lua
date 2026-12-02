-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local security = require("security")
local json = require("json")
local process = require("process")
local M = {}
local types = require("types")
local function ensure(db: sql.DB): error?
    local _, err = db:execute("CREATE TABLE IF NOT EXISTS work_test_plugin_fold (board_id TEXT NOT NULL, seq BIGINT NOT NULL, item_id TEXT NOT NULL, event_type TEXT NOT NULL, actor_id TEXT NOT NULL, marker TEXT NOT NULL, deliveries BIGINT NOT NULL, PRIMARY KEY (board_id, seq))", {})
    return err
end
local function lifecycle(db: sql.DB): error?
    local _, err = db:execute([[CREATE TABLE IF NOT EXISTS work_test_plugin_lifecycle (
        board_id TEXT NOT NULL, attachment_id TEXT NOT NULL, phase TEXT NOT NULL)]], {})
    return err
end

local function notify(topic: string, attachment: string): (boolean?, error?)
    local name = "work.fixture.lifecycle." .. topic .. "." .. attachment
    local pid, err = process.registry.lookup(name, process.registry.LOCAL)
    if err and not errors.is(err, errors.NOT_FOUND) then return nil, err end
    if pid then return process.send(pid, name, attachment) end
    return true, nil
end

function M.attached(input: { board_id: string, attachment_id: string }): (boolean?, error?)
    local db = assert(sql.get("app:db"))
    assert(not lifecycle(db))
    local _, err = db:execute("INSERT INTO work_test_plugin_lifecycle VALUES ($1,$2,'attached')", { input.board_id, input.attachment_id })
    db:release()
    return not err or nil, err
end

function M.detached(input: { board_id: string, attachment_id: string }): (boolean?, error?)
    local component = require("component")
    local context, context_err = component.get_private_context(input.attachment_id)
    if context_err or not context then return nil, context_err end
    local db, db_err = sql.get("app:db")
    if db_err or not db then return nil, db_err end
    local setup_err = lifecycle(db)
    if setup_err then db:release(); return nil, setup_err end

    local release_name = "work.fixture.lifecycle.release." .. input.attachment_id
    local release
    if context.config.marker == "lifecycle-proof-held" then
        local listen_err
        release, listen_err = process.listen(release_name)
        if listen_err or not release then db:release(); return nil, listen_err end
        local _, register_err = process.registry.register(release_name)
        if register_err then
            process.unlisten(release)
            db:release()
            return nil, register_err
        end
    end
    local params = { input.board_id, input.attachment_id }
    local _, err = db:execute("INSERT INTO work_test_plugin_lifecycle VALUES ($1,$2,'detached')", params)
    local _, release_err = db:release()
    err = err or release_err
    if release then
        if not err then
            local _, notify_err = notify("detached", input.attachment_id)
            err = notify_err
        end
        if not err then
            local channel = require("channel")
            local time = require("time")
            local deadline = time.after("8s")
            local selected = channel.select({ release:case_receive(), deadline:case_receive() })
            if selected.channel ~= release then
                err = errors.new({ kind = errors.TIMEOUT, message = "test releases the leased detach callback" })
            end
        end
        local _, unregister_err = process.registry.unregister(release_name)
        local _, unlisten_err = process.unlisten(release)
        err = err or unregister_err or unlisten_err
    end
    return not err or nil, err
end

type Map = { [string]: unknown }
type Change = { item_id: string, updated_seq: integer, op: string, values: { estimate: integer? }? }
type Body = { worker_config: { plugin: string, input: string, attachment_id: string, revision: integer }, token: string?, delivered: { unknown }?, patches: { Map }? }
type Input = { thread_id: string, projection: { id: string, kind: string, body: Body }, range: { from_seq: integer, to_seq: integer }, events: { Map }?, worker_input_mode: string }
type Feed = { config: { fail: boolean?, marker: string? }, changes: { Change }, token: string, done: boolean }
function M.run(input: Input): (Map?, error?)
    local board = require("board")
    local body = input.projection.body
    local handle, open_err = board.board()
    if not handle then return nil, open_err end
    local page, ferr = handle:plugin_feed({ board_id = input.thread_id, plugin = body.worker_config.plugin,
        attachment_id = body.worker_config.attachment_id, projection_id = input.projection.id,
        kind = input.projection.kind, token = body.token })
    if ferr or not page then return nil, ferr end
    local feed = page :: Feed
    if feed.config.fail then
        return nil, errors.new({ kind = errors.INVALID, message = "plugin fold refuses this configuration", details = { code = "plugin_fold_refused" } })
    end
    local db, err = sql.get("app:db")
    if err or not db then return nil, err end
    local derr = ensure(db)
    if derr then db:release(); return nil, derr end
    if feed.config.marker == "lifecycle-proof" or feed.config.marker == "lifecycle-proof-held" then
        assert(not lifecycle(db))
        local proof, perr = db:query([[SELECT phase FROM work_test_plugin_lifecycle
            WHERE board_id = $1 AND attachment_id = $2 AND phase = 'attached']], { input.thread_id, body.worker_config.attachment_id })
        if perr then db:release(); return nil, perr end
        if #proof ~= 1 then
            db:release()
            return nil, errors.new({ kind = errors.INVALID, message = "first feed page requires one attached callback",
                details = { code = "test_attachment_order" } })
        end
    end
    local tx, terr = db:begin()
    if terr or not tx then db:release(); return nil, terr end
    for _, event in ipairs(feed.changes) do
        -- Model T3's 80 logged minutes in this fixture without depending on Time's worker.
        local estimate = event.values and event.values.estimate
        local marker = estimate and (estimate < 80 and "over_estimate" or "within_estimate") or feed.config.marker or "initial"
        local _, werr = tx:execute("INSERT INTO work_test_plugin_fold (board_id, seq, item_id, event_type, actor_id, marker, deliveries) VALUES ($1, $2, $3, $4, $5, $6, 1) ON CONFLICT (board_id, seq) DO UPDATE SET marker=excluded.marker, deliveries=work_test_plugin_fold.deliveries+1", { input.thread_id, event.updated_seq, event.item_id, event.op, (security.actor() :: security.Actor):id(), marker })
        if werr then tx:rollback(); db:release(); return nil, werr end
    end
    local _, cerr = tx:commit()
    local _, rerr = db:release()
    if cerr or rerr then return nil, cerr or rerr end
    body.token = feed.token
    local output: Map = { worker_config = body.worker_config, token = body.token,
        observed_mode = input.worker_input_mode, received_events = input.events ~= nil }
    return { body = output, last_seq = feed.done and input.range.to_seq or input.range.from_seq - 1 }, nil
end

function M.events(input: Input): (Map?, error?)
    local body = input.projection.body
    local delivered, patches = body.delivered or {}, body.patches or {}
    for _, event in ipairs(input.events or {}) do
        delivered[#delivered + 1] = event.type
        local value = event.body
        if type(value) == "string" then value = assert(json.decode(value)) end
        if type(value) == "table" and value.patch then
            patches[#patches + 1] = { seq = event.seq, schema_generation = value.schema_generation }
        end
    end
    return { body = { worker_config = body.worker_config, observed_mode = input.worker_input_mode, delivered = delivered, patches = patches },
        last_seq = input.range.to_seq }, nil
end

function M.delete(): ({ success: boolean }?, error?)
    local ctx = require("ctx")
    local component = require("component")
    local context, err = component.get_private_context(ctx.get("component_id") :: string)
    if err or not context then return nil, err end
    local db, derr = sql.get("app:db")
    if derr or not db then return nil, derr end
    local cerr = ensure(db)
    if cerr then db:release(); return nil, cerr end
    local proof_required = context.config.marker == "lifecycle-proof" or context.config.marker == "lifecycle-proof-held"
    if proof_required then
        assert(not lifecycle(db))
        local attachment = ctx.get("component_id") :: string
        local proof = assert(db:query([[SELECT phase FROM work_test_plugin_lifecycle
            WHERE board_id = $1 AND attachment_id = $2 AND phase = 'detached']], { context.board_id, attachment }))
        assert(#proof == 1, "teardown requires one detached callback")
    end
    local _, werr = db:execute("DELETE FROM work_test_plugin_fold WHERE board_id = $1", { context.board_id })
    local _, rerr = db:release()
    if werr or rerr then return nil, werr or rerr end
    if proof_required then
        local attachment = ctx.get("component_id") :: string
        local _, notify_err = notify("teardown", attachment)
        if notify_err then return nil, notify_err end
    end
    return { success = true }, nil
end
function M.match(request: types.ScopeRequest): (types.ScopeResult?, error?)
    local db = assert(sql.get("app:db"))
    local err = ensure(db)
    if err then db:release(); return nil, err end
    local marker = request.params.marker and request.params.marker.eq
    local seq = request.params.seq and request.params.seq.eq
    local synthetic = marker == "verification_budget"
    local rows, err = db:query([[SELECT DISTINCT item_id FROM work_test_plugin_fold
        WHERE board_id = $1 AND item_id > $2 AND ($3 = '' OR marker = $3) AND ($4 = 0 OR seq = $4)
        ORDER BY item_id LIMIT $5]], { request.board_id, synthetic and "" or (request.after or ""),
        synthetic and "" or (marker or ""), seq or 0, request.limit + 1 })
    db:release()
    if err then return nil, err end
    local ids: { string } = table.create(1, 0)
    if synthetic then
        local start = tonumber(request.after) or 0
        for i = 1, request.limit do ids[i] = "fixture-missing-" .. tostring(start + i) end
        local item = rows[start // request.limit + 1]
        if item then ids[1] = item.item_id :: string end
        return { ids = ids, after = tostring(start + request.limit) }, nil
    end
    for i = 1, math.min(#rows, request.limit) do ids[i] = rows[i].item_id :: string end
    return { ids = ids, after = rows[request.limit + 1] and ids[request.limit] or nil }, nil
end

function M.resolve_ids(request: types.SearchRequest): (types.SearchMatch?, error?)
    local db = assert(sql.get("app:db"))
    local rows, err = db:query([[SELECT DISTINCT item_id FROM work_test_plugin_fold
        WHERE board_id = $1 AND item_id = $2 ORDER BY item_id LIMIT $3]], { request.board_id, request.query, request.limit })
    db:release()
    if err then return nil, err end
    local ids: { string } = table.create(1, 0)
    for i, row in ipairs(rows) do ids[i] = row.item_id :: string end
    return { ids = ids }, nil
end

return M
