-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local item_repo = require("item_repo")
local item_index = require("item_index")
local storage_types = require("storage_types")
local limits = require("limits")
local peers = require("peers")
local reference_page = require("reference_page")
local groups = require("groups")
local budget = require("budget")
local transitions = require("transitions")
-- The query compiler builds the predicate, ordering, keyset page and capped count.
local security = require("security")
local access = require("access")
local tables = require("tables")
local database = require("database")
local codec = require("codec")
local board_meta = require("board_meta")
local generated = require("generated")
local filter = require("filter")
local resolve = require("resolve")
local item_view = require("item_view")
local domain = require("domain")
local types = require("types")
local predicates = require("predicates")
local search = require("search")
local seams = require("seams")
local scopes = require("scopes")
local scope_types = require("scope_types")
local threads = require("threads")
local component = require("component")

local failure = require("failure")
local rules = require("rules")
local query_sql = require("query_sql")
local principals = require("principals")
local M = {}
local hooks: domain.PredicateHooks = { operand = seams.operand, search = search.predicate }
local function includes(list: { string }?, name: string): boolean
    for _, value in ipairs(list or {}) do if value == name then return true end end
    return false
end
local QUERY_KEYS: { [string]: boolean } = { budget = true, include = true, group_by = true, sub_group_by = true, group_after = true,
    group_limit = true, measures = true, board_id = true, where = true, scopes = true, order = true, after = true, limit = true,
    min_seq = true, include_trashed = true, require_complete = true }
local COUNT_KEYS: { [string]: boolean } = { budget = true, board_id = true, where = true, scopes = true, min_seq = true, include_trashed = true }
local BULK_SCAN_LIMIT = 200000

local function validate(request: domain.QueryRequest, counted: boolean): error?
    local allowed = counted and COUNT_KEYS or QUERY_KEYS
    for key in pairs(request) do
        if not allowed[key] then return access.invalid("unsupported query option " .. tostring(key)) end
    end
    local group_err = groups.validate(request)
    if group_err then return group_err end
    if request.include ~= nil then
        if type(request.include) ~= "table" then return access.invalid("query include takes gate, awaiting and transitions") end
        local seen: { [string]: boolean } = {}
        for _, name in ipairs(request.include) do
            if (name ~= "gate" and name ~= "transitions" and name ~= "awaiting") or seen[name] then return access.invalid("query include takes gate, awaiting and transitions once each") end
            seen[name] = true
        end
    end
    if request.after ~= nil then
        if type(request.after) ~= "table" or type(request.after.id) ~= "string" or request.after.id == "" then
            return access.invalid("after is a cursor from a previous page")
        end
        for key in pairs(request.after) do
            if key ~= "id" and key ~= "v" and key ~= "keys" then return access.invalid("after has unknown key " .. tostring(key)) end
        end
        if request.after.v ~= nil and type(request.after.v) ~= "string" and type(request.after.v) ~= "number" then
            return access.invalid("after holds a stored sort value")
        end
    end
    if request.limit ~= nil and (type(request.limit) ~= "number" or math.tointeger(request.limit) == nil) then return access.invalid("limit is an integer") end
    if request.min_seq ~= nil and (type(request.min_seq) ~= "number" or math.tointeger(request.min_seq) == nil or request.min_seq < 0) then
        return access.invalid("min_seq is a nonnegative integer")
    end
    if request.limit ~= nil and (request.limit < 1 or request.limit > 200) then return access.invalid("limit must be 1..200") end
    if request.include_trashed ~= nil and type(request.include_trashed) ~= "boolean" then return access.invalid("include_trashed is a boolean") end
    if request.require_complete ~= nil and type(request.require_complete) ~= "boolean" then return access.invalid("require_complete is a boolean") end
    return nil
end

function M.order(order: domain.Order?): ({ domain.Sort }?, error?)
    if not order then return { { field = "rank" } }, nil end
    if type(order) ~= "table" then return nil, access.invalid("order takes up to three indexed fields") end
    local list = (order :: domain.Sort).field and { order :: domain.Sort } or order :: { domain.Sort }
    if #list < 1 or #list > 3 then return nil, access.invalid("order takes one to three fields") end
    for _, sort in ipairs(list) do
        if type(sort) ~= "table" or type(sort.field) ~= "string" or sort.field == "" then return nil, access.invalid("order needs a field") end
        for key in pairs(sort) do if key ~= "field" and key ~= "dir" and key ~= "ctx" then return nil, access.invalid("unknown order option") end end
        if sort.dir and sort.dir ~= "asc" and sort.dir ~= "desc" then return nil, access.invalid("order dir is asc or desc") end
    end
    return list, nil
end


local function pending(tx: storage_types.Executor, board: domain.Board, request: domain.QueryRequest, counted: boolean): (boolean, error?)
    local used: { [string]: boolean } = {}
    if board.compiled.visibility then used[board.compiled.visibility.field] = true end
    local _, ierr = predicates.inspect(request.where, used, 1)
    if ierr then return false, ierr end
    if not counted then
        local sort, serr = M.order(request.order)
        if serr then return false, serr end
        for _, key in ipairs(sort or {}) do used[key.field] = true end
        if request.group_by then used[request.group_by] = true end
        if request.sub_group_by then used[request.sub_group_by] = true end
        for _, measure in ipairs(request.measures or {}) do used[measure.field] = true end
    end
    return board_meta.rebuilding(tx, board, used)
end

local function search_reader(board: domain.Board, grants: { [string]: boolean }?): domain.Reader
    local actor = security.actor()
    return { board_id = board.board_id, actor = actor and actor:id(), search = board.compiled.scopes,
        search_model = board.compiled, plugins = board.compiled.plugins,
        allows = function(level: string): boolean return level == "read" or (grants ~= nil and grants[level] == true) end }
end

local function projection_fence(board_id: string, projection: domain.ScopeProjection, wanted: integer): (types.ProjectionPosition?, error?)
    local cursor, err = threads.projection_cursor(board_id, projection.kind, "kickside.work.plugin:" .. projection.plugin)
    if err and not errors.is(err, errors.NOT_FOUND) then return nil, err end
    local applied = cursor and cursor.last_seq or 0
    if applied < wanted then
        return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "Plugin projection has not reached the required position",
            details = { code = "projection_pending", min_seq = wanted, applied_seq = applied } })
    end
    return cursor, nil
end

local function selection_incomplete(): error
    return errors.new({ kind = errors.CONFLICT, message = "The selection could not be proven complete.",
        details = { code = "selection_incomplete" } })
end

local function verify_scopes(tx: storage_types.Executor, board: domain.Board, dialect: string, pages: { scope_types.ScopePages },
    retain_all: boolean): (types.ScopeSelection?, error?)
    local visible, err = query_sql.visibility(board, dialect)("i")
    if err or not visible then return nil, err end
    local admitted: { [string]: boolean }? = nil
    local candidates: { [string]: boolean }? = nil
    local incomplete = false
    for _, page in ipairs(pages) do
        local verified: { [string]: boolean } = {}
        local raw: { [string]: boolean } = {}
        for _, batch in ipairs(page.batches) do
            if #batch > 0 then
                local _, err = item_index.match(tx, board.board_id, visible, batch, nil, verified)
                if err then return nil, err end
                if retain_all then for _, id in ipairs(batch) do raw[id] = true end end
            end
        end
        if admitted then for id in pairs(admitted) do if not verified[id] then admitted[id] = nil end end
        else admitted = verified end
        if candidates then for id in pairs(candidates) do if not raw[id] then candidates[id] = nil end end
        else candidates = raw end
        incomplete = incomplete or page.incomplete == true
    end
    local ids, all = {} :: { string }, {} :: { string }
    for id in pairs(admitted or {}) do ids[#ids + 1] = id end
    for id in pairs(candidates or {}) do all[#all + 1] = id end
    table.sort(ids)
    table.sort(all)
    return { ids = ids, all = all, incomplete = incomplete }, nil
end

local function with_query_snapshot<T: domain.ReadStamp>(request: domain.QueryRequest, grants: { [string]: boolean },
    fn: (storage_types.Executor, domain.Board, string, domain.SearchResults?, types.ScopeSelection?) -> (T?, error?),
    context: types.ReadContext?, required_access: integer?): (T?, error?)
    local matches: { [string]: boolean } = {}
    local _, inspect_err = predicates.inspect(request.where, {}, 1, matches)
    if inspect_err then return nil, inspect_err end
    local search_ids: domain.SearchResults? = nil
    local scope_pages: { scope_types.ScopePages } = {}
    local selected: domain.Board? = nil
    local wanted = request.min_seq or 0
    local positions: { types.ScopePosition } = {}
    local prepare: types.SnapshotPreparation? = nil
    local requested = request.scopes or {}
    if next(matches) ~= nil or #requested > 0 then
        prepare = function(board: domain.Board): error?
            selected = board
            local reader = search_reader(board, grants)
            if wanted > 0 then
                reader.scope_fence = function(projection: domain.ScopeProjection): error?
                    for _, position in ipairs(positions) do
                        if position.projection.plugin == projection.plugin and position.projection.kind == projection.kind then return nil end
                    end
                    local cursor, err = projection_fence(board.board_id, projection, wanted)
                    if err or not cursor then return err end
                    positions[#positions + 1] = { projection = projection, cursor = cursor }
                    return nil
                end
            end
            local remaining = context and context.scope_remaining or scopes.VERIFICATION_LIMIT
            local allowance = context and context.allowance
            local function expired(): boolean return allowance ~= nil and budget.expired(allowance) end
            for _, query in ipairs(requested) do
                local choice, err = scopes.admit(reader, query)
                if err or not choice then return err end
                local page, err = scopes.match(choice.id, board, query.where, remaining, expired)
                if err or not page then return err end
                scope_pages[#scope_pages + 1], remaining = page, page.remaining
            end
            if context then context.scope_remaining = remaining end
            if next(matches) ~= nil then
                local prepared, err = search.prepare(reader, board, matches)
                if err then return err end
                search_ids = prepared
            end
            return nil
        end
    end
    local result, err = access.with_snapshot(request.board_id, request.min_seq, function(tx: storage_types.Executor, board: domain.Board, dialect: string): (T?, error?)
        if selected and (selected.applied_seq ~= board.applied_seq or selected.generation ~= board.generation) then
            return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "Work changed while resolving candidates",
                details = { code = search_ids and "search_snapshot_changed" or "scope_snapshot_changed" } })
        end
        local scope_ids: types.ScopeSelection? = nil
        if #scope_pages > 0 then
            local verified, err = verify_scopes(tx, board, dialect, scope_pages, request.require_complete == true)
            if err or not verified then return nil, err end
            scope_ids = verified
        end
        return fn(tx, board, dialect, search_ids, scope_ids)
    end, context, request.budget, request.where, required_access, prepare)
    if err or not result then return nil, err end
    for _, position in ipairs(positions) do
        local cursor, err = projection_fence(request.board_id, position.projection, wanted)
        if err then return nil, err end
        if not cursor or cursor.id ~= position.cursor.id or cursor.generation ~= position.cursor.generation then
            return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "Plugin projection changed during the read",
                details = { code = "projection_pending", min_seq = wanted } })
        end
    end
    return result, nil
end

local function compile(tx: storage_types.Executor, dialect: string, board: domain.Board, request: domain.QueryRequest, counted: boolean, grants: { [string]: boolean }?, additional: { domain.Condition }?, scan: integer?, order: { domain.Sort }?,
    definition_only: boolean?, ids: domain.SearchResults?, unfiltered: boolean?, scope_ids: { string }?): (storage_types.Plan?, error?)
    local berr = predicates.bounds(request.where)
    if berr then return nil, berr end
    local sort, serr = M.order(request.order)
    if serr then return nil, serr end
    local actor = security.actor()
    local caller = search_reader(board, grants)
    caller.search_definition, caller.search_ids = definition_only, ids
    caller.awaiting = function(alias: string): (domain.Condition?, error?)
        if definition_only then return { sql = "1=0", args = {} }, nil end
        return query_sql.awaiting_condition(tx, board, actor:id(), alias)
    end
    if definition_only then
        for _, scope in ipairs(request.scopes or {}) do
            local _, err = scopes.admit(caller, scope)
            if err then return nil, err end
        end
    end
    local visible = query_sql.visibility(board, dialect)
    local visibility, verr = visible("i")
    if verr or not visibility then return nil, verr end
    local conditions: { domain.Condition } = { query_sql.life_condition(request.include_trashed) }
    if not unfiltered then conditions[#conditions + 1] = visibility end
    for _, condition in ipairs(additional or {}) do conditions[#conditions + 1] = condition end
    local groups: { string }? = nil
    if request.group_by then groups = { request.group_by } end
    if groups and request.sub_group_by then groups[2] = request.sub_group_by end
    local resolver = definition_only and predicates.targets(board.compiled, nil, {}) or resolve.resolver(tx, board)
    resolver = rules.resolver(board, resolver)
    local t = generated.spec(board.board_id, tables.layout(board.compiled), board.model.relations)
    local filters: { domain.Condition } = {}
    if request.where ~= nil then
        local node, err = filter.compile(request.where, { reader = caller, relations = t.relations, resolve = resolver }, hooks)
        if err or not node then return nil, err end
        local condition, cerr = query_sql.render(node, { names = t.names, dialect = dialect, board_id = board.board_id,
            visibility = visible, awaiting = caller.awaiting })
        if cerr or not condition then return nil, cerr end
        filters[1] = condition
    end
    if scope_ids then filters[#filters + 1] = item_index.candidates(scope_ids) end
    return query_sql.plan(t, dialect, board.board_id, {
        scan = scan or (request.budget and request.budget.rows or 200000), live_only = not request.include_trashed,
        groups = groups, measures = request.measures, sorts = order or sort, after = request.after, count = counted and 10000 or nil,
    }, resolver, conditions, filters, request.limit or 50)
end

local function scope_grants(request: domain.QueryRequest): ({ [string]: boolean }?, error?)
    local out: { [string]: boolean } = { read = true }
    local _, err, matching = predicates.inspect(request.where, {}, 1)
    if err then return nil, err end
    if #(request.scopes or {}) == 0 and not matching then return out end
    for level, mask in pairs({ write = component.ACCESS.WRITE, admin = component.ACCESS.ADMIN }) do
        local _, err = component.validate_access(request.board_id, mask)
        local allowed, aerr = failure.authorization(err :: error?)
        if aerr then return nil, aerr end
        out[level] = allowed
    end
    return out
end

local function read_page(tx: storage_types.Executor, board: domain.Board, plan: storage_types.Plan, allowance: types.ReadAllowance,
    order: { domain.Sort }, request: domain.QueryRequest, listing: boolean?): (types.QueryPage?, error?)
    local limit = request.limit or 50
    if budget.check(allowance) then
        return { items = {}, cursors = {}, reindexing = false, incomplete = true }, nil
    end
    local position, cursor_err = groups.position(board, request)
    if cursor_err then return nil, cursor_err end
    local selected, qerr = query_sql.rows(tx, plan)
    if qerr or not selected then return nil, qerr end
    local rows, stopped = selected.rows, selected.scan_cursor
    local clipped = #rows > plan.take
    local admitted = math.min(#rows, plan.take)
    local scanned = selected.inspected or admitted
    -- The seek budgets group candidates independently of the ordinary, capped item page.
    if not plan.group_seek then allowance.remaining = allowance.remaining - scanned end

    local flat: { domain.Row } = {}
    for i = 1, math.min(admitted, limit) do flat[i] = rows[i] end
    local grouped, gerr = groups.collect(tx, board, request, plan, allowance, order, position, rows, clipped or stopped ~= nil)
    if gerr or not grouped then return nil, gerr end
    scanned = scanned + grouped.scanned
    local ids: { string } = {}
    local included: { [string]: boolean } = {}
    local function include(list: { domain.Row })
        for _, row in ipairs(list) do
            local id = row.item_id :: string
            if not included[id] then
                included[id] = true
                ids[#ids + 1] = id
            end
        end
    end
    include(flat)
    groups.include_rows(grouped, include)
    local settings, settings_err = limits.read()
    if settings_err or not settings then return nil, settings_err end
    local by_id: { [string]: domain.ItemView } = {}
    local include_gate, include_awaiting = includes(request.include, "gate"), includes(request.include, "awaiting")
    -- Group pages can select more than one ordinary page of documents.
    for first = 1, #ids, 200 do
        local batch: { string } = {}
        for i = first, math.min(first + 199, #ids) do batch[#batch + 1] = ids[i] end
        local loaded, lerr = item_repo.many(tx, board.board_id, batch, settings.storage_batch)
        if lerr or not loaded then return nil, lerr end
        for _, item in ipairs(loaded) do
            local view, verr = item_view.render(tx, board, item, include_gate, include_awaiting)
            if verr or not view then return nil, verr end
            by_id[item.item_id] = view
        end
        if #loaded ~= #batch then
            return nil, errors.new({ details = { code = "internal" }, kind = errors.INTERNAL, message = "query index names a missing item" })
        end
        if listing ~= nil then
            local listed, err = transitions.list(tx, board, loaded, board.dialect :: string, listing)
            if err then return nil, err end
            for _, item in ipairs(loaded) do by_id[item.item_id].transitions = listed[item.item_id] end
        end
    end
    local function views(list: { domain.Row }): { domain.ItemView }
        local result: { domain.ItemView } = {}
        for i, row in ipairs(list) do result[i] = by_id[row.item_id :: string] end
        return result
    end
    local rendered = groups.render(grouped, board, request, plan, order, views)
    local cursors: { domain.Cursor } = {}
    for i, row in ipairs(flat) do cursors[i] = query_sql.cursor_of(row, #order) end
    local following = rows[#flat + 1] and query_sql.cursor_of(rows[#flat + 1], #order)
    local after = following and cursors[#flat] or stopped
    return { items = views(flat), groups = rendered, group_after = grouped.after, cursors = cursors, after = after, following = following,
        reindexing = false, scanned = scanned, group_limited = grouped.limited or nil,
        incomplete = grouped.limited or (stopped ~= nil and not following) or (clipped and plan.take < limit) }, nil
end

-- matching evaluates a feed selection in its existing committed snapshot.
function M.matching(tx: storage_types.Executor, board: domain.Board, dialect: string, where: domain.Where, ids: { string }): ({ [string]: boolean }?, error?)
    local request: domain.QueryRequest = { board_id = board.board_id, where = where, limit = math.max(1, #ids) }
    local rebuilding, pending_err = pending(tx, board, request, false)
    if pending_err then return nil, pending_err end
    if rebuilding then
        return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "source selection awaits its indexes",
            details = { code = "projection_pending" } })
    end
    local plan, err = compile(tx, dialect, board, request, false, { read = true }, { item_index.candidates(ids) })
    if err or not plan then return nil, err end
    local page, read_err = query_sql.rows(tx, plan)
    if read_err or not page then return nil, read_err end
    local selected: { [string]: boolean } = {}
    for _, row in ipairs(page.rows) do
        local id, decode_err = codec.need(row, "item_id")
        if decode_err then return nil, decode_err end
        selected[id :: string] = true
    end
    return selected, nil
end

local function restricted(): error
    return errors.new({ kind = errors.PERMISSION_DENIED, message = "Selection is unavailable under the caller's access.",
        details = { code = "selection_restricted" } })
end

-- Verify visibility across the filter before applying any page or grouping.
local function complete(tx: storage_types.Executor, board: domain.Board, dialect: string, request: domain.QueryRequest,
    grants: { [string]: boolean }?, scan: integer?, ids: domain.SearchResults?, scope_ids: types.ScopeSelection?): error?
    local visibility = board.compiled.visibility
    if not visibility or (visibility.bypass == "admin" and board.caller and board.caller.admin) then return nil end
    local selection: domain.QueryRequest = { board_id = board.board_id, where = request.where, scopes = request.scopes,
        include_trashed = request.include_trashed, min_seq = request.min_seq }
    local expected: integer? = nil
    local refusal = scope_ids and selection_incomplete or restricted
    for _, unfiltered in ipairs({ true, false }) do
        local plan, err = compile(tx, dialect, board, selection, true, grants, nil, scan, {}, nil, ids, unfiltered, scope_ids and scope_ids.all)
        if err or not plan or not plan.count then return err or refusal() end
        local total, count_err = query_sql.total(tx, plan.count)
        if count_err or not total then return count_err or refusal() end
        if total.estimated or (expected ~= nil and total.total ~= expected) then return refusal() end
        expected = total.total
    end
    return nil
end

function M.page(request: domain.QueryRequest, context: types.ReadContext?, check: types.PageCheck?, reference: types.ReferenceOrder?): (types.QueryPage?, error?)
    local verr = validate(request, false)
    if verr then return nil, verr end
    local listing: boolean? = nil
    if includes(request.include, "transitions") then
        local writable, err = access.writable(request.board_id)
        if err then return nil, err end
        listing = writable
    end
    local shared: types.ReadContext = context or ({ admitted = {}, holders = {} } :: types.ReadContext)
    local allowance = shared.allowance
    if not allowance then
        local started, allowance_err = budget.start(request.budget)
        if allowance_err or not started then return nil, allowance_err end
        allowance = started
    end
    shared.allowance, shared.partial = allowance, true
    local scan = math.max(1, math.min(allowance.remaining, request.budget and request.budget.rows or 200000))
    local grants, gerr = scope_grants(request)
    if gerr or not grants then return nil, gerr end
    local order, serr = M.order(request.order)
    if serr or not order then return nil, serr end
    local nulls = reference_page.nulls(reference)
    local sort = nulls and {} or order
    local catalog: { [string]: domain.Field } = {}
    local result, read_err = with_query_snapshot(request, grants, function(tx: storage_types.Executor, board: domain.Board, dialect: string, search_ids: domain.SearchResults?, scope_ids: types.ScopeSelection?): (types.QueryPage?, error?)
        if budget.expired(allowance) then
            if request.require_complete and #(request.scopes or {}) > 0 then return nil, selection_incomplete() end
            return { items = {}, cursors = {}, reindexing = false, incomplete = true }, nil
        end
        catalog = peers.catalog(board)
        if check then
            local cerr = check(board)
            if cerr then return nil, cerr end
        end
        local extra: { domain.Condition }? = nil
        if reference then
            local ref_err: error?
            extra, ref_err = reference_page.conditions(board, request, order, reference)
            if ref_err then return nil, ref_err end
        end
        local plan, err = compile(tx, dialect, board, request, false, grants, extra, scan, sort, nil, search_ids, nil, scope_ids and scope_ids.ids)
        if err or not plan then return nil, err end
        local rebuilding, perr = pending(tx, board, request, false)
        if perr then return nil, perr end
        if request.require_complete and scope_ids and (scope_ids.incomplete or rebuilding or (search_ids and search_ids.incomplete)) then
            return nil, selection_incomplete()
        end
        if rebuilding then return { items = {}, cursors = {}, reindexing = true }, nil end
        if request.require_complete then
            if search_ids and search_ids.incomplete then return { items = {}, cursors = {}, reindexing = false, incomplete = true }, nil end
            local cerr = complete(tx, board, dialect, request, grants, scan, search_ids, scope_ids)
            if cerr then return nil, cerr end
        end
        local page, err = read_page(tx, board, plan, allowance, sort, request, listing)
        if page and ((search_ids and search_ids.incomplete) or (scope_ids and scope_ids.incomplete)) then
            page.incomplete, page.groups, page.group_after = true, nil, nil
        end
        return page :: types.QueryPage?, err
    end, shared)
    if read_err or not result then return nil, read_err end
    local err = peers.page(result, peers.redactor(catalog))
    if err then return nil, err end
    if reference and result.scanned ~= nil then
        local err = reference_page.filter(result, request.board_id, order[1].field, nulls, reference.admission)
        if err then return nil, err end
    end
    if budget.check(allowance) then
        result.incomplete, result.groups, result.group_after = true, nil, nil
    end
    return result :: types.QueryPage, nil
end

-- An edit can affect a subset of a scope, while visibility must cover the whole
-- scope. Both filters use the ordinary indexed query compiler in one snapshot.
function M.select_for_edit(request: domain.QueryRequest, scope: domain.Where, field_code: string): (domain.EditSelection?, error?)
    local err = validate(request, false)
    if err then return nil, err end
    local mask = (component.ACCESS.READ :: integer) | (component.ACCESS.WRITE :: integer)
    local grants = { read = true }
    return with_query_snapshot(request, grants, function(tx: storage_types.Executor, board: domain.Board, dialect: string, ids: domain.SearchResults?, scope_ids: types.ScopeSelection?): (domain.EditSelection?, error?)
        local field = board.model.fields[field_code]
        if not field or not rules.field(board, field, "read") then return nil, restricted() end
        local rebuilding, rerr = pending(tx, board, request, false)
        if rerr then return nil, rerr end
        if rebuilding then
            return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "Selection awaits its indexes.",
                details = { code = "projection_pending" } })
        end
        local coverage_err = complete(tx, board, dialect, { board_id = board.board_id, where = scope })
        if coverage_err then return nil, coverage_err end
        local plan, plan_err = compile(tx, dialect, board, request, false, grants, nil, nil, nil, nil, ids, nil, scope_ids and scope_ids.ids)
        if plan_err or not plan then return nil, plan_err end
        local page, rows_err = query_sql.rows(tx, plan)
        if rows_err or not page then return nil, rows_err end
        if page.scan_cursor then return nil, restricted() end
        local rows = page.rows
        if #rows > plan.take then return { members = {}, over_limit = true }, nil end
        local ids: { string } = {}
        for _, row in ipairs(rows) do ids[#ids + 1] = row.item_id :: string end
        local settings, settings_err = limits.read()
        if settings_err or not settings then return nil, settings_err end
        local items, items_err = item_repo.many(tx, board.board_id, ids, settings.storage_batch)
        if items_err or not items then return nil, items_err end
        if #items ~= #ids then
            return nil, errors.new({ kind = errors.INTERNAL, message = "Selection index names a missing item.", details = { code = "row_corrupt" } })
        end
        local by_id: { [string]: integer } = {}
        for _, item in ipairs(items) do
            if not rules.field(board, field, "write", item.document) then return nil, restricted() end
            by_id[item.item_id] = item.version
        end
        local members: { domain.EditMember } = table.create(0, 1)
        for _, id in ipairs(ids) do members[#members + 1] = { item_id = id, version = by_id[id] } end
        return { members = members }, nil
    end, nil, mask)
end

function M.freeze(request: domain.QueryRequest): ({ string }?, error?)
    local err = validate(request, true)
    if err then return nil, err end
    local grants, gerr = scope_grants(request)
    if gerr or not grants then return nil, gerr end
    local frozen, ferr = with_query_snapshot(request, grants, function(tx: storage_types.Executor, board: domain.Board, dialect: string, search_ids: domain.SearchResults?, scope_ids: types.ScopeSelection?): ({ ids: { string }, as_of: integer?, generation: integer? }?, error?)
        if scope_ids and scope_ids.incomplete then return nil, selection_incomplete() end
        if search_ids and search_ids.incomplete then
            return nil, errors.new({ kind = errors.INVALID, message = "Bulk selection requires complete search results.",
                details = { code = "bulk_selection_limit" } })
        end
        local rebuilding, perr = pending(tx, board, request, true)
        if perr then return nil, perr end
        if rebuilding then return nil, errors.new({ kind = errors.UNAVAILABLE, message = "bulk selection awaits indexes", details = { code = "projection_pending" } }) end
        request.limit = BULK_SCAN_LIMIT
        local plan, cerr = compile(tx, dialect, board, request, false, grants, nil, BULK_SCAN_LIMIT, {}, nil, search_ids, nil, scope_ids and scope_ids.ids)
        if cerr or not plan then return nil, cerr end
        local page, rerr = query_sql.rows(tx, plan)
        if rerr or not page then return nil, rerr end
        if page.scan_cursor or #page.rows > BULK_SCAN_LIMIT then
            return nil, errors.new({ kind = errors.INVALID, message = "bulk selection exceeds its scan budget", details = { code = "bulk_selection_limit" } })
        end
        local ids: { string } = {}
        for _, row in ipairs(page.rows) do
            local id, derr = codec.need(row, "item_id")
            if derr then return nil, derr end
            ids[#ids + 1] = id :: string
        end
        table.sort(ids)
        return { ids = ids }, nil
    end, nil)
    if ferr or not frozen then return nil, ferr end
    return frozen.ids, nil
end

function M.query(request: domain.QueryRequest): (domain.QueryResult?, error?)
    local page, err = M.page(request)
    if err or not page then return nil, err end
    return { incomplete = page.incomplete, group_limited = page.group_limited, items = page.items, groups = page.groups, group_after = page.group_after,
        after = page.after, reindexing = page.reindexing, as_of = page.as_of, generation = page.generation }, nil
end

function M.count(request: domain.QueryRequest): (domain.CountResult?, error?)
    local verr = validate(request, true)
    if verr then return nil, verr end
    local allowance, allowance_err = budget.start(request.budget)
    if allowance_err or not allowance then return nil, allowance_err end
    local grants, gerr = scope_grants(request)
    if gerr or not grants then return nil, gerr end
    return with_query_snapshot(request, grants, function(tx: storage_types.Executor, board: domain.Board, dialect: string, search_ids: domain.SearchResults?, scope_ids: types.ScopeSelection?): (domain.CountResult?, error?)
        if budget.expired(allowance) then return { total = 0, estimated = true, incomplete = true, reindexing = false }, nil end
        local plan, err = compile(tx, dialect, board, request, true, grants, nil, nil, nil, nil, search_ids, nil, scope_ids and scope_ids.ids)
        if err or not plan or not plan.count then return nil, err end
        local rebuilding, perr = pending(tx, board, request, true)
        if perr then return nil, perr end
        if rebuilding then return { reindexing = true }, nil end
        local count, cerr = query_sql.total(tx, plan.count)
        if cerr or not count then return nil, cerr end
        local incomplete = (search_ids and search_ids.incomplete) or (scope_ids and scope_ids.incomplete) or count.estimated or budget.expired(allowance)
        return { total = count.total, estimated = incomplete, incomplete = incomplete, reindexing = false }, nil
    end, { allowance = allowance, partial = true, admitted = {}, holders = {} })
end

function M.explain(request: domain.QueryRequest): (domain.ExplainResult?, error?)
    local verr = validate(request, false)
    if verr then return nil, verr end
    local allowance, allowance_err = budget.start(request.budget)
    if allowance_err or not allowance then return nil, allowance_err end
    local grants, gerr = scope_grants(request)
    if gerr or not grants then return nil, gerr end
    local access_grants, aerr = access.effective(request.board_id)
    if aerr or not access_grants then return nil, aerr end
    local result, rerr = with_query_snapshot(request, grants, function(tx: storage_types.Executor, board: domain.Board, dialect: string, search_ids: domain.SearchResults?, scope_ids: types.ScopeSelection?): (domain.ExplainResult?, error?)
        local plan, err = compile(tx, dialect, board, request, false, grants, nil, nil, nil, nil, search_ids, nil, scope_ids and scope_ids.ids)
        if err or not plan then return nil, err end
        local statement, args = "", {} :: { unknown }
        if plan.group_seek then
            local grouped_statement, grouped_args, err = groups.statement(plan.group_seek, board, request, allowance)
            if err or not grouped_statement or not grouped_args then return nil, err end
            statement, args = grouped_statement, grouped_args
        else
            statement, args = query_sql.statement(plan, dialect)
        end
        local indexes, ierr = query_sql.explain_indexes(tx, dialect, statement, args)
        if ierr or not indexes then return nil, ierr end
        local admitted: { string } = {}
        for _, scope in ipairs(request.scopes or {}) do admitted[#admitted + 1] = scope.id end
        return { access = access_grants, incomplete = (search_ids and search_ids.incomplete) or (scope_ids and scope_ids.incomplete), plan = { statement = statement, args = args, indexes = indexes }, scopes = admitted, visibility = { life = not request.include_trashed } }, nil
    end, { allowance = allowance, admitted = {}, holders = {} })
    if rerr or not result then return nil, rerr end
    local usage, uerr = budget.usage(allowance)
    if uerr or not usage then return nil, uerr end
    result.budget = usage
    return result :: domain.ExplainResult, nil
end

-- Check a query without reading its candidates or resolving operands against items.
function M.validate_admitted(db: storage_types.Executor, board: domain.Board, dialect: string, request: domain.QueryRequest): error?
    local verr = validate(request, false)
    if verr then return verr end
    local grants, gerr = scope_grants(request)
    if gerr or not grants then return gerr end
    local _, err = compile(db, dialect, board, request, false, grants, nil, nil, nil, true)
    return err
end

-- Check a saved query against the next schema before its tables and rows exist.
function M.validate_definition(request: domain.QueryRequest, compiled: domain.Compiled, model: domain.Model): error?
    local board = { board_id = request.board_id, key_prefix = compiled.key_prefix, compiled = compiled, model = model,
        memberships = {} } :: domain.Board
    local aerr = principals.resolve(board)
    if aerr then return aerr end
    local db, derr = database.open()
    if derr or not db then return derr end
    board.dialect = db:type()
    local err = M.validate_admitted(db, board, db:type(), request)
    db:release()
    return err
end

return M
