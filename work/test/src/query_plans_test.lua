-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_repo = require("board_repo")
local item_repo = require("item_repo")
local alias_repo = require("alias_repo")
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local sql = require("sql")
local tables = require("tables")
local process_repo = require("process_repo")
local item_index = require("item_index")
local operation_steps = require("operation_steps")
local authorization = require("authorization")
local scoped = require("scoped")

type Database = typeof(assert(sql.get("app:db")))
type Transaction = typeof(assert(assert(sql.get("app:db")):begin()))
type Params = { unknown }
type QueryRecorder = { query: (self: QueryRecorder, statement: string, params: Params) -> ({ { [string]: unknown } }, error?) }

local function query_recorder(tx: Transaction, record: (string, Params) -> ()): Transaction
    local recorder: QueryRecorder = {
        query = function(_, statement, params)
            record(statement, params)
            return tx:query(statement, params)
        end,
    }
    -- The readers under test only call query.
    return (recorder :: unknown) :: Transaction
end

local function explain(db: Database, statement: string, args: Params, tx: Transaction?)
    local pg = db:type() == "postgres"
    local prefix = pg and "EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF) " or "EXPLAIN QUERY PLAN "
    local executor = tx or db
    local result = assert(executor:query(prefix .. statement, args))
    local lines: { string } = {}
    for _, row in ipairs(result) do
        lines[#lines + 1] = (pg and row["QUERY PLAN"] or row.detail) :: string
    end
    return table.concat(lines, "\n")
end

local function add_children(h: fixture.Handle, parent: string, count: integer)
    local ops: { steps.Map } = {}
    for i = 1, count do ops[i] = { op = "create", type = "task", parent = parent } end
    return steps.apply_batches(h, ops)
end

local function stage_board(): fixture.Handle
    local d = fixture.declaration(fixture.fresh_prefix())
    d.processes = { { id = "delivery", initial = "build", states = {
        { id = "build", category = "started", kind = "automated", run = { stage = "build" } },
        { id = "ready", category = "completed" },
    }, transitions = {
        { id = "finish", from = { "build" }, to = "ready" },
        { id = "restart", from = { "ready" }, to = "build" },
    } } }
    return fixture.board({ declaration = d })
end

local function define()
    test.describe("stage-run query plans", function()
        test.it("reads a committed stage result on the supplied executor", function()
            local board = stage_board()
            local item = steps.create(board, "task")
            local result = steps.call(board, "report", { item = item, visit = 1, attempt = 1, outcome = "passed" })
            test.eq(result.outcomes[1].status, "applied")
            local db = assert(sql.get("app:db"))
            local tx = assert(db:begin())
            local run = assert(process_repo.stage_run(tx, board.id, item, 1, 1))
            local absent, err = process_repo.stage_run(tx, board.id, item, 1, 2)
            assert(tx:rollback())
            db:release()
            test.eq(run.outcome, "passed")
            test.is_nil(err)
            test.is_nil(absent)
        end)

        test.it("seeks by visit and attempt and only returns requested visits", function()
            local board = stage_board()
            local item = steps.create(board, "task")
            local visits: { integer } = {}
            for i = 1, 5 do
                local run = steps.call(board, "list_stage_runs", { item = { id = item } }).stage_runs[1]
                visits[i] = run.visit
                if i < 5 then
                    local result = steps.call(board, "report", { item = item, visit = run.visit, attempt = 1, outcome = "passed" })
                    test.eq(result.outcomes[1].status, "applied")
                    steps.apply_batches(board, {
                        { op = "transition", item = item, transition = "finish" },
                        { op = "transition", item = item, transition = "restart" },
                    })
                end
            end
            local db = assert(sql.get("app:db"))
            local tx = assert(db:begin())
            local plan = ""
            local probe = query_recorder(tx, function(statement, params)
                plan = explain(db, statement, params, tx)
            end)
            local deep = assert(process_repo.stage_runs(probe, board.id, item, 2, visits[4], 1))
            local current = assert(process_repo.stage_runs(tx, board.id, item, 10, nil, nil, { visits[5], visits[2] }))
            assert(tx:rollback())
            db:release()
            test.eq(#deep, 2)
            test.eq(deep[1].visit, visits[3]); test.eq(deep[1].attempt, 1)
            test.eq(deep[2].visit, visits[2])
            test.eq(#current, 2)
            test.eq(current[1].visit, visits[5]); test.eq(current[2].visit, visits[2])
            test.is_true(plan:find("(visit,attempt)<(?,?)", 1, true) ~= nil
                or plan:find("ROW(visit, attempt) <", 1, true) ~= nil, plan)
        end)
    end)

    test.describe("move subtree query plans", function()
        test.it("seeks only the matching ancestor range and caps a deep read", function()
            local board = fixture.board()
            local other = steps.create(board, "task")
            add_children(board, other, 480)
            local root = steps.create(board, "task")
            local chain = { root }
            for i = 2, 5 do chain[i] = steps.create(board, "task", nil, chain[i - 1]) end
            local gone = steps.create(board, "task", nil, root)
            steps.apply_batches(board, { { op = "delete", item = gone } })
            local db = assert(sql.get("app:db"))
            local ancestors = tables.names(board.id).set
            assert(db:execute("ANALYZE " .. ancestors, {}))
            local tx = assert(db:begin())
            local plan = ""
            local probe = query_recorder(tx, function(statement, params)
                plan = explain(db, statement, params, tx)
            end)
            local dialect = db:type()
            local root_item = assert(item_repo.get(tx, board.id, root))
            local rows = assert(item_index.live_subtree(probe, root_item, 5001, dialect))
            local dense = assert(item_repo.get(tx, board.id, other))
            local capped = assert(item_index.live_subtree(tx, dense, 3, dialect))
            assert(tx:rollback())
            db:release()

            test.eq(#rows, #chain)
            for i, id in ipairs(chain) do test.eq(rows[i].item_id, id) end
            test.eq(#capped, 3)
            test.eq(capped[1].item_id, other)
            test.is_true(capped[2].item_id < capped[3].item_id)
            test.is_true(plan:find(ancestors .. "_lookup", 1, true) ~= nil, plan)
            test.is_true(plan:find("col=? AND value_key=?", 1, true) ~= nil
                or plan:find("Index Cond:", 1, true) ~= nil and plan:find("value_key =", 1, true) ~= nil, plan)
            if dialect == "postgres" then
                local probes = plan:match("Subquery Scan on i %(actual rows=%d+ loops=(%d+)%)")
                test.eq(tonumber(probes), #chain, plan)
                test.is_true(plan:find("Seq Scan", 1, true) == nil, plan)
            else
                test.is_true(plan:find("TEMP B-TREE", 1, true) == nil, plan)
            end
        end)

        test.it("seeks both PostgreSQL item keys even when board statistics precede the insert", function()
            local db = assert(sql.get("app:db"))
            if db:type() ~= "postgres" then db:release(); return end
            local unrelated = fixture.board()
            add_children(unrelated, steps.create(unrelated, "task"), 480)
            assert(db:execute("ANALYZE kickside_work_item", {}))
            local board = fixture.board()
            local root = steps.create(board, "task")
            add_children(board, root, 400)
            local tx = assert(db:begin())
            local plan = ""
            local probe = query_recorder(tx, function(statement, params)
                plan = explain(db, statement, params, tx)
            end)
            local root_item = assert(item_repo.get(tx, board.id, root))
            local rows = assert(item_index.live_subtree(probe, root_item, 401, db:type()))
            assert(tx:rollback())
            db:release()

            test.eq(#rows, 401)
            test.eq(rows[1].item_id, root)
            local key = "Index Scan using kickside_work_item_pkey"
            test.is_true(plan:find(key, 1, true) ~= nil, plan)
            test.is_true(plan:find("ROW(board_id, item_id) >=", 1, true) ~= nil, plan)
        end)
    end)

    test.describe("move alias query plans", function()
        test.it("seeks an endpoint miss and the inbound aliases after a committed move", function()
            local admin = scoped.admin()
            local source, target = scoped.board(admin), scoped.board(admin)
            local root = steps.create(source, "task")
            add_children(source, root, 420)
            local started = steps.call(source, "move", operation_steps.move_request(target, root, "alias-plan"))
            steps.wait_for_slot(started.job_id :: string)
            authorization.fail(target.id, authorization.ACCESS.READ, "")
            local status, status_err = source.call("move_status", { move_id = started.move_id })
            local reads = authorization.calls(target.id, authorization.ACCESS.READ)
            authorization.clear(target.id)
            assert(status, "read committed move status: " .. steps.detail(status_err))
            test.eq(status.status, "done")
            test.eq(#status.items, 421)
            test.eq(reads, 1, "one destination admission covers every returned item")
            local moved = steps.call(target, "query", { where = { field = "parent", op = "is_null", value = true } })
            test.eq(#moved.items, 1)
            local destination = moved.items[1].id
            test.eq(destination, status.item)
            local db = assert(sql.get("app:db"))
            assert(db:execute("ANALYZE kickside_work_key_alias", {}))
            local tx = assert(db:begin())
            local plan = ""
            local probe = query_recorder(tx, function(statement, params)
                plan = explain(db, statement, params, tx)
            end)
            local endpoint = assert(alias_repo.endpoint(probe, { board = source.id, item = "missing" }))
            local incoming = explain(db, [[SELECT key FROM kickside_work_key_alias WHERE to_board_id=$1 AND to_item_id=$2]],
                { target.id, destination }, tx)
            assert(tx:rollback())
            db:release()
            test.eq(endpoint.item, "missing")
            test.is_true(plan:find("kickside_work_key_alias_endpoint", 1, true) ~= nil, plan)
            test.is_true(incoming:find("kickside_work_key_alias_destination", 1, true) ~= nil, incoming)
        end)

        test.it("caps redirect traversal even if the queried aliases form a longer chain", function()
            local probes = 0
            local executor = { query = function(_, _, params: Params)
                probes = probes + 1
                local n = assert(tonumber(params[2]))
                if n == 34 then return {}, nil end
                return { { to_board_id = "chain", to_item_id = tostring(n + 1) } }, nil
            end }
            local counter = (executor :: unknown) :: Transaction
            local endpoint, err = alias_repo.endpoint(counter, { board = "chain", item = "1" })
            test.is_nil(endpoint)
            test.eq(assert(err):details().code, "key_alias_hop_limit")
            test.eq(probes, 33)
            probes = 0
            local last = assert(alias_repo.endpoint(counter, { board = "chain", item = "2" }))
            test.eq(last.item, "34")
            test.eq(probes, 33)
        end)
    end)

    test.describe("Work indexed query plans", function()
        local board, db, title, set_lookup, numeric_after, rank_after, needle, through, updated
        test.before_all(function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            declaration.fields[1].index = "key"
            declaration.fields[4].index = "key"
            declaration.policy = { audit = "off" }
            board = fixture.board({ declaration = declaration, policy = "app:query_fixture_calls" })
            local ops: { steps.Map } = {}
            for i = 1, 5201 do
                local value = i == 5201 and "needle" or "common-" .. i
                ops[i] = { op = "create", type = "task", values = {
                    title = value, estimate = i, labels = { i == 5201 and "needle" or "common" },
                } }
            end
            local outcomes = steps.apply_batches(board, ops)
            local parent = steps.create(board, "task")
            steps.create(board, "task", nil, parent)
            needle = outcomes[5201].item
            local before = steps.call(board, "get", { item = { id = outcomes[5200].item } }).item
            numeric_after = { id = before.id, v = before.values.estimate }
            rank_after = { id = before.id, v = before.rank }
            updated = before.updated_seq
            through = steps.call(board, "get_schema", {}).as_of
            db = assert(sql.get("app:db"))
            local held = assert(board_repo.get(db, board.id))
            local names = tables.names(board.id)
            title = "f" .. held.model.fields.title.id .. "_key"
            set_lookup = names.set .. "_lookup"
            assert(db:execute("ANALYZE " .. names.item, {}))
            assert(db:execute("ANALYZE " .. names.set, {}))
            assert(db:execute("ANALYZE kickside_work_item", {}))
        end)
        test.after_all(function() if db then db:release() end end)

        test.it("seeks and streams a rank or numeric page without sorting the population", function()
            local sorted = {}
            for _, request in ipairs({
                {limit=10},
                {limit=10,order={field="rank",dir="desc"}},
                {limit=10,order={field="estimate"}},
                {limit=10,order={field="estimate",dir="desc"}},
                {limit=10,order={field="estimate"},after=numeric_after},
            }) do
                local plan = assert(board.call("explain", request)).plan
                local output = explain(db, plan.statement, plan.args)
                print("ORDER SQL " .. plan.statement .. "\n" .. output)
                if output:find("Sort",1,true) or output:find("TEMP B-TREE",1,true) then sorted[#sorted+1] = plan.statement .. "\n" .. output end
            end
            test.eq(#sorted, 0, table.concat(sorted, "\n\n"))
        end)

        test.it("does not walk the whole board before returning an indexed exact match", function()
            local selection = {field="title", op="eq", value="needle"}
            local plan = assert(board.call("explain", {limit=10, where=selection})).plan
            print("EXACT MATCH SQL " .. plan.statement .. "\n" .. explain(db, plan.statement, plan.args))
            local page = assert(board.call("direct", {target="app:query_plan_read_page", input={board_id=board.id, limit=10, where=selection}}))
            test.eq(#page.items, 1)
            test.eq(page.scanned, 1, "the index should charge the single matching candidate")
        end)

        test.it("turns a selective text prefix into an indexed range", function()
            local plan = assert(board.call("explain", {limit=10, where={field="title", op="starts_with", value="needle"}})).plan
            local output = explain(db, plan.statement, plan.args)
            print("PREFIX SQL " .. plan.statement .. "\n" .. output)
            test.is_true(output:find("Index Cond:",1,true) ~= nil and output:find(title .. " >=",1,true) ~= nil
                or output:find(title .. ">?",1,true) ~= nil, output)
        end)

        test.it("drives a selective positive membership filter from the set lookup index", function()
            local plan = assert(board.call("explain", {limit=10, where={field="labels", op="has", value="needle"}})).plan
            local output = explain(db, plan.statement, plan.args)
            print("MEMBERSHIP SQL " .. plan.statement .. "\n" .. output)
            test.is_true(output:find(set_lookup,1,true) ~= nil, output)
        end)

        test.it("seeks directly to the numeric cursor and change-feed tuple", function()
            local plan = assert(board.call("explain", { limit = 10, order = { field = "estimate" },
                after = numeric_after })).plan
            local numeric = explain(db, plan.statement, plan.args)
            test.is_true(numeric:find("(f2_number,item_id)>(?,?)", 1, true) ~= nil
                or numeric:find("ROW(f2_number, item_id) >", 1, true) ~= nil, numeric)
            local feed = explain(db, [[SELECT updated_seq, item_id FROM kickside_work_item
                WHERE board_id = $1 AND updated_seq <= $2 AND (updated_seq, item_id) > ($3, $4)
                ORDER BY updated_seq, item_id LIMIT $5]], { board.id, through, updated, numeric_after.id, 10 })
            test.is_true(feed:find("(updated_seq,item_id)>(?,?)", 1, true) ~= nil
                or feed:find("ROW(updated_seq, item_id) >", 1, true) ~= nil, feed)
        end)

        test.it("bounds sparse contains even on an empty page", function()
            for _, where in ipairs({
                { field = "title", op = "contains", value = "needle" },
            }) do
                local request = { board_id = board.id, limit = 10, where = where, budget = { rows = 16 } }
                local page = assert(board.call("direct", { target = "app:query_plan_read_page", input = request }))
                test.eq(page.scanned, 16)
                test.eq(#page.items, 0)
                test.not_nil(page.after)
                request.after = rank_after
                page = assert(board.call("direct", { target = "app:query_plan_read_page", input = request }))
                test.eq(#page.items, 1)
                test.eq(page.items[1].id, needle)
                test.is_true(page.scanned <= 16)
            end
        end)

        local function below_window(where)
            local page = assert(board.call("direct", { target = "app:query_plan_read_page",
                input = { board_id = board.id, where = where, limit = 1, budget = { rows = 1 } } }))
            test.eq(#page.items, 0, "the sparse match lies outside the candidate allowance")
            test.eq(page.scanned, 1)
            test.not_nil(page.after)
        end
        test.it("charges leading candidates before evaluating children", function()
            below_window({ children = true, q = "some" })
        end)
        test.it("charges leading candidates before evaluating mixed conjunctions", function()
            below_window({ ["and"] = {
                { field = "type", op = "eq", value = "task" },
                { field = "title", op = "contains", value = "needle" },
            } })
        end)

        test.it("uses a composite rank seek inside a bounded substring continuation", function()
            local plan = assert(board.call("explain", { limit = 10, budget = { rows = 16 },
                where = { field = "title", op = "contains", value = "needle" },
                after = rank_after })).plan
            local output = explain(db, plan.statement, plan.args)
            print("BOUNDED RANK SQL " .. plan.statement .. "\n" .. output)
            test.is_true(output:find("(rank,item_id)>(?,?)", 1, true) ~= nil
                or output:find("ROW(rank, item_id) >", 1, true) ~= nil, output)
        end)

    end)
end

return { run = test.run_cases(define) }
