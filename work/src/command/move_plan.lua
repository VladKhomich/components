-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_repo = require("board_repo")
local item_repo = require("item_repo")
local plan_rules = require("plan_rules")
local identifiers = require("identifiers")
local storage = require("storage")
local uuid = require("uuid")
local component = require("component")
local database = require("database")
local item_index = require("item_index")
local link_repo = require("link_repo")
local principals = require("principals")
local failure = require("failure")
local writer = require("writer")
local prepare_context = require("prepare_context")
local fields = require("fields")
local rules = require("rules")
local types = require("types")
local domain = require("domain")
local prepare = require("prepare")
local defaults = require("defaults")
local receipts = require("receipts")
local clock = require("clock")
local consts = require("consts")
local peers = require("peers")
local limits = require("limits")
local M = {}
local SUBTREE_LIMIT = 5000
local EDGE_LIMIT = 5000
local SOURCE_BATCH = 100

local function refused(plan: domain.MovePlan, code: string, message: string): domain.MovePlan
    plan.allowed = false
    plan.findings[#plan.findings + 1] = { code = code, message = message }
    return plan
end
local function mapped(plan: domain.MovePlan, result: domain.OpPlan): boolean
    if result.status == "applied" or result.status == "unchanged" then return true end
    plan.allowed = false
    for _, finding in ipairs(result.findings or {}) do plan.findings[#plan.findings + 1] = finding end
    return false
end
function M.access(request: domain.MoveRequest): error?
    local err = writer.require_access(request.board_id, writer.write_access())
    if err then return err end
    err = writer.require_access(request.board_id, component.ACCESS.DELETE :: integer)
    if err then return err end
    return writer.require_access(request.to_board, component.ACCESS.WRITE :: integer)
end

local function build(tx: storage.Transaction, source: domain.Board, target: domain.Board, request: domain.MoveRequest, dialect: string, source_seq: integer): (domain.MovePlan?, error?)
    local plan: domain.MovePlan = { allowed = true, findings = {}, items = {}, links = {}, to_board = target.board_id,
        from_board = source.board_id, source_seq = math.max(source.applied_seq, source_seq), target_seq = target.applied_seq, target_digest = target.digest }
    local ctx = prepare_context.context(tx, source, writer.actor_id(), writer.stamp_now(), dialect)
    local root, rerr = prepare_context.read(ctx, request.item)
    if rerr then return nil, rerr end
    if not root or root.life ~= "live" then return refused(plan, "move_item_unavailable", "move requires a live visible item"), nil end
    local rows, err = item_index.live_subtree(tx, root, SUBTREE_LIMIT + 1, dialect)
    if err or not rows then return nil, err end
    if #rows > SUBTREE_LIMIT then return refused(plan, "move_subtree_limit", "move holds at most 5000 subtree items"), nil end
    local mapping = request.map
    local ids: { [string]: string } = {}
    for _, row in ipairs(rows) do ids[row.item_id] = uuid.v4() end
    plan.item = ids[root.item_id]
    local parents: { [string]: boolean } = {}
    for _, row in ipairs(rows) do if row.parent_id then parents[row.parent_id] = true end end
    for _, row in ipairs(rows) do
        local id = row.item_id
        local item, ierr = prepare_context.read(ctx, id)
        if ierr then return nil, ierr end
        if not item or item.life ~= "live" then return refused(plan, "move_subtree_unavailable", "every subtree item is live and visible"), nil end
        local from_type = source.model.item_types[item.type]
        if not from_type then return refused(plan, "move_type_unknown", "source type is absent"), nil end
        if parents[id] and from_type.move_children == "refuse" then
            return refused(plan, "move_children_refused", "item type refuses moving its children"), nil
        end
        local type_id = mapping.type and mapping.type[item.type] or item.type
        local carried = target.model.item_types[type_id]
        if not carried then return refused(plan, "move_type_unknown", "mapped target type is absent"), nil end
        local values: domain.Row = {}
        local clear: { string } = {}
        local used: { [string]: boolean } = {}
        local carries: { [string]: boolean } = {}
        for _, code in ipairs(carried.fields) do carries[code] = true end
        for key, cell in pairs(item.document) do
            local field = source.model.by_id[math.tointeger(tonumber(key)) :: integer]
            if not field then return refused(plan, "move_field_unknown", "retained field needs a declared mapping"), nil end
            if field.type ~= "counter" and field.type ~= "rollup" and field.type ~= "formula" and field.type ~= "rank" then
                local code: string | boolean = mapping.fields and mapping.fields[field.code] ~= nil and mapping.fields[field.code] or field.code
                if mapping.fields and mapping.fields[field.code] == false then code = false end
                if code ~= false then
                    if not rules.field(source, field, "read", item.document) then return refused(plan, "move_field_denied", "move requires reading each mapped field"), nil end
                    local name = code :: string
                    local into = target.model.fields[name]
                    if not into or not carries[name] then return refused(plan, "move_field_unknown", "mapped target field is absent from the type"), nil end
                    if used[name] then return refused(plan, "move_field_collision", "two fields map to one target field"), nil end
                    used[name] = true
                    if cell.c == 1 then clear[#clear + 1] = name
                    elseif cell.p ~= nil then
                        local surface, serr = fields.surface(field, cell.p)
                        if serr then return nil, serr end
                        if field.type == "item" then
                            local function repoint(value: unknown): domain.Target
                                local ref = value :: domain.Target
                                if ref.board == source.board_id and ids[ref.item] then
                                    return { board = target.board_id, item = ids[ref.item] :: string }
                                end
                                return ref
                            end
                            if field.cardinality == "one" then surface = repoint(surface)
                            else
                                local refs: { domain.Target } = {}
                                for _, value in ipairs(surface :: { unknown }) do refs[#refs + 1] = repoint(value) end
                                surface = refs
                            end
                        end
                        values[name] = surface
                    end
                end
            end
        end
        local move: domain.MoveItem = { from = id, item = ids[id] :: string, type = type_id, state = mapping.state and mapping.state[item.state] or item.state,
            values = values, clear = clear, parent = item.parent_id and ids[item.parent_id] or nil, version = item.version,
            old_key = identifiers.key_of(source.key_prefix, item.number) }
        plan.items[#plan.items + 1] = move
    end
    local edges: { [string]: { domain.Row } } = {}
    local remaining = EDGE_LIMIT
    for first = 1, #plan.items, SOURCE_BATCH do
        local sources: { string } = {}
        for i = first, math.min(first + SOURCE_BATCH - 1, #plan.items) do
            sources[#sources + 1] = plan.items[i].from
        end
        local links, lerr = link_repo.outgoing(tx, source.board_id, sources, remaining + 1)
        if lerr or not links then return nil, lerr end
        if #links > remaining then
            return refused(plan, "move_edge_limit", "move holds at most " .. EDGE_LIMIT .. " outgoing relation edges"), nil
        end
        remaining = remaining - #links
        for _, link in ipairs(links) do
            local from = link.from_id :: string
            local outgoing = edges[from] or {}
            outgoing[#outgoing + 1], edges[from] = link, outgoing
        end
    end
    local linked: { [string]: boolean } = {}
    for _, item in ipairs(plan.items) do
        for _, link in ipairs(edges[item.from] or {}) do
            local peer_board, peer_id = link.to_board_id :: string, link.to_id :: string
            if peer_board == source.board_id and ids[peer_id] then peer_board, peer_id = target.board_id, ids[peer_id] end
            local relation = mapping.relations and mapping.relations[link.type :: string] or link.type :: string
            local key = item.item .. ":" .. relation .. ":" .. peer_board .. ":" .. peer_id
            if not linked[key] then
                linked[key] = true
                plan.links[#plan.links + 1] = { item = item.item, type = relation, target = { board = peer_board, item = peer_id } }
            end
        end
    end
    return plan, nil
end
function M.prepare(plan: domain.MovePlan, operation_id: string?): ({ domain.Write }?, error?)
    local deadline, deadline_err = limits.deadline("command_deadline_ms")
    if deadline_err or not deadline then return nil, deadline_err end
    local covered, cerr = receipts.covered(plan.to_board, deadline)
    if cerr or not covered then return nil, cerr end
    local ops: { domain.Op } = {}
    for _, item in ipairs(plan.items) do
        ops[#ops + 1] = { op = "create", item = item.item, type = item.type, state = item.state,
            values = item.values, clear = item.clear, parent = item.parent,
            moved_from = { board = plan.from_board :: string, item = item.from }, operation_id = operation_id }
    end
    for _, link in ipairs(plan.links) do ops[#ops + 1] = { op = "link", item = link.item, type = link.type, target = link.target } end
    local indices: { integer } = {}
    for i = 1, #ops do indices[i] = i end
    local settings, serr = defaults.read()
    if serr or not settings then return nil, serr end
    local planned: { domain.OpPlan }
    local board, perr = database.with_db(function(db): (domain.Board?, error?)
        local selected, built, err = prepare.read(db, plan.to_board, ops, indices, writer.actor_id(), writer.stamp_now(), settings, deadline)
        planned = built
        return selected, err
    end)
    if perr then return nil, perr end
    if not board then return nil, errors.new({ kind = errors.NOT_FOUND, message = "move target is absent", details = { code = "move_board_not_found" } }) end
    plan.target_seq = math.max(board.applied_seq, covered)
    for _, result in ipairs(planned) do if not mapped(plan, result) then return {}, nil end end
    return plan_rules.writes(planned, indices, ops), nil
end
function M.plan(request: domain.MoveRequest): (domain.MovePlan?, error?)
    local aerr = M.access(request)
    if aerr then return nil, aerr end
    if request.board_id == request.to_board then return nil, errors.new({ kind = errors.INVALID, message = "move requires different boards", details = { code = "move_same_board" } }) end
    local deadline, deadline_err = limits.deadline("command_deadline_ms")
    if deadline_err or not deadline then return nil, deadline_err end
    local covered, cerr = receipts.covered(request.board_id, deadline)
    if cerr or not covered then return nil, cerr end
    local pair, read_err = database.with_db(function(db): ({ source: domain.Board, target: domain.Board }?, error?)
        local source, serr = board_repo.get(db, request.board_id)
        local target, terr = board_repo.get(db, request.to_board)
        if serr or terr then return nil, serr or terr end
        if not source or not target then
            return nil, errors.new({ kind = errors.NOT_FOUND, message = "move board is absent", details = { code = "move_board_not_found" } })
        end
        return { source = source, target = target }, nil
    end)
    if not pair then return nil, read_err end
    local source, target = pair.source, pair.target
    local perr = principals.resolve(source) or principals.resolve(target)
    if perr then return nil, perr end
    local settings, settings_err = defaults.read()
    if not settings then return nil, settings_err end
    local plan, err = database.with_snapshot(deadline, function(tx: storage.Transaction, dialect: string): (domain.MovePlan?, error?)
        local source_snapshot, source_err = prepare.board(tx, request.board_id, source, settings, dialect)
        if source_err or not source_snapshot then return nil, source_err end
        local target_snapshot, target_err = prepare.board(tx, request.to_board, target, settings, dialect)
        if target_err or not target_snapshot then return nil, target_err end
        return build(tx, source_snapshot, target_snapshot, request, dialect, covered)
    end)
    if err or not plan or not plan.allowed then return plan :: domain.MovePlan?, err end
    local _, perr = M.prepare(plan :: domain.MovePlan, nil)
    if perr then return nil, perr end
    return plan :: domain.MovePlan, nil
end
-- Execution rechecks the frozen population under the operation's live identity.
function M.source(plan: domain.MovePlan, mapping: domain.MoveMap): error?
    local _, read_err = database.with_db(function(db): (boolean?, error?)
        local board, berr = board_repo.get(db, plan.from_board :: string)
        if berr or not board then return nil, berr or failure.invalid("move source is absent") end
        local perr = principals.resolve(board)
        if perr then return nil, perr end
        for _, moved in ipairs(plan.items) do
            local item, ierr = item_repo.get(db, board.board_id, moved.from)
            if ierr then return nil, ierr end
            if not item or not rules.visible(board, item.document) then
                return nil, errors.new({ kind = errors.PERMISSION_DENIED, retryable = false, message = "move source item is unavailable",
                    details = { code = "move_source_denied" } })
            end
            for key in pairs(item.document) do
                local field = board.model.by_id[math.tointeger(tonumber(key)) :: integer]
                if not field then return nil, failure.invalid("move source field is absent") end
                if field.type ~= "counter" and field.type ~= "rollup" and field.type ~= "formula" and field.type ~= "rank"
                    and (not mapping.fields or mapping.fields[field.code] ~= false)
                    and not rules.field(board, field, "read", item.document) then
                    return nil, errors.new({ kind = errors.PERMISSION_DENIED, retryable = false,
                        message = "move requires reading each mapped field", details = { code = "move_field_denied" } })
                end
            end
        end
        return true, nil
    end)
    return read_err
end

-- New destination ids in the mapped subtree have already been authorized by plan.
function M.redact(plan: domain.MovePlan): error?
    local internal: { [string]: boolean } = {}
    for _, item in ipairs(plan.items) do internal[item.item] = true end
    local function reference(raw: unknown): (unknown, error?)
        local ref = raw :: domain.Target
        if ref.board == plan.to_board and internal[ref.item] then return raw, nil end
        return peers.reference(raw)
    end
    for _, link in ipairs(plan.links) do
        local value, err = reference(link.target)
        if err then return err end
        link.target = value :: domain.Target
    end
    local board, berr = database.with_db(function(db)
        return board_repo.get(db, plan.to_board)
    end)
    if berr or not board then return berr end
    for _, item in ipairs(plan.items) do
        for code, value in pairs(item.values) do
            local field = board.model.fields[code]
            if field and field.type == "item" then
                if field.cardinality == "one" then
                    local surface, serr = reference(value)
                    if serr then return serr end
                    item.values[code] = surface
                else
                    for i, ref in ipairs(value :: { unknown }) do
                        local surface, serr = reference(ref)
                        if serr then return serr end
                        (value :: { unknown })[i] = surface
                    end
                end
            end
        end
    end
    return nil
end
return M
