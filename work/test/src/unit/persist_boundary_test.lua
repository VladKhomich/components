-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local test = require("test")
local db = require("db")
local clock = require("clock")
local registry = require("registry")
local sql = require("sql")
local uuid = require("uuid")
local scoped = require("scoped")
local steps = require("steps")
local fixture = require("fixture")
local board_repo = require("board_repo")

local function define()
    test.describe("Work persistence", function()
        test.it("rolls back writes when a transaction callback returns an error", function()
            local owner = uuid.v4()
            local failure = errors.new({kind = errors.INVALID, message = "rollback probe", details = {code = "rollback_probe"}})
            local result, err = db.with_tx(function(tx: sql.Transaction): (boolean?, error?)
                assert(tx:execute("INSERT INTO work_test_rollback (id) VALUES ($1)", {owner}))
                return true, failure
            end)
            test.is_nil(result)
            test.eq(assert(err):details().code, "rollback_probe")
            local connection = assert(db.open())
            local rows, query_err = connection:query("SELECT id FROM work_test_rollback WHERE id = $1", {owner})
            connection:release()
            test.is_nil(query_err)
            test.eq(#assert(rows), 0)
        end)

        test.it("rejects an expired snapshot before running its callback", function()
            local called = false
            local result, err = db.with_snapshot(clock.deadline(0, time.now()), function(_tx: sql.Transaction): (boolean?, error?)
                called = true
                return true, nil
            end)
            test.is_nil(result)
            test.eq(assert(err):kind(), errors.TIMEOUT)
            test.eq(err:details().code, "read_deadline")
            test.is_false(called)
        end)

        test.it("reads pack metadata from the supplied transaction", function()
            local admin = scoped.admin()
            local pack = "app.pack_catalog:kanban_pack"
            local board = assert(admin.call("create", { idempotency_key = uuid.v4(), pack = pack, starter = false }))
            steps.pack_done(board.job_id)
            local schema = assert(admin.call("get_schema", {}, board.board_id))
            local connection = assert(db.open())
            local tx = assert(connection:begin())
            local packs, err = board_repo.packs(tx, {board.board_id}, pack)
            assert(tx:rollback())
            connection:release()
            test.is_nil(err)
            test.eq(#assert(packs), 1)
            test.eq(packs[1].board_id, board.board_id)
            test.eq(packs[1].digest, schema.pack.digest)
        end)
    end)
end

local function configuration()
    test.describe("Work database configuration", function()
        test.it("returns a native unavailable error when the database requirement is unset", function()
            local config = assert(registry.get("kickside.work.persist:config"))
            local id, err = db.db_id()
            local test_entry = assert(registry.get("app:persist_configuration_test"))
            local unset = type(config.meta.db_id) ~= "string" or config.meta.db_id == ""
            test.eq(unset, test_entry.meta.expect_unset == true)
            if not unset then
                test.is_nil(err)
                test.eq(id, config.meta.db_id)
            else
                test.is_nil(id)
                test.eq(assert(err):kind(), errors.UNAVAILABLE)
                test.eq(err:details().code, "database_unavailable")
            end
        end)
    end)
end

local function publication()
    test.describe("Work metadata publication", function()
        test.it("returns the metadata service outcome from the post-commit hook", function()
            local funcs = require("funcs")
            local board = fixture.board({bare = true})
            assert(board.call("update", {title = "Committed title"}))
            local service = assert(registry.get("kickside.component.binding:component_service_impl"))
            local refuses_metadata = service.data.contracts[1].methods.set_meta == "app:reject_work_metadata"
            local result, err = funcs.call("kickside.work.binding:projection_committed", {thread_id = board.id})
            if refuses_metadata then
                test.is_nil(result)
                test.eq(assert(err):kind(), errors.UNAVAILABLE)
                test.eq(err:details().code, "fixture_metadata_unavailable")
            else
                test.is_nil(err)
                test.is_true(assert(result).published)
            end
        end)

        test.it("returns an error when a committed relation hint cannot be decoded", function()
            local funcs = require("funcs")
            local board = fixture.board({bare = true})
            local result, err = funcs.call("kickside.work.binding:projection_committed", {
                thread_id = board.id,
                range = {to_seq = 1},
                events = {{seq = 1, type = "kickside.work.events:item.linked", body = false}},
            })
            test.is_nil(result)
            test.eq(assert(err):kind(), errors.INTERNAL)
            test.eq(err:details().code, "row_corrupt")
        end)

        test.it("keeps a board update committed when publishing metadata fails", function()
            local board = fixture.board({bare = true})
            local updated, err = board.call("update", {title = "Committed title"})
            local connection = assert(db.open())
            local row, read_err = board_repo.get_meta(connection, board.id)
            connection:release()
            test.is_nil(read_err)
            test.eq(assert(row).title, "Committed title")
            test.is_nil(err)
            test.eq(updated.status, "updated")
        end)
    end)
end

local function wake()
    test.describe("Work projection job wake", function()
        test.it("returns a retryable wake error after the fold commits", function()
            local funcs = require("funcs")
            local source = assert(registry.get("kickside.work.persist:projection"))
            local target = "app:projection_wake_probe"
            local fold = "app:projection_fold_stub"
            local jobs = "app:projection_jobs_stub"
            local data = source.data
            data.imports.jobs = jobs
            data.imports.board_fold = fold
            local changes = assert(registry.snapshot()):changes()
            changes:create({id = fold, kind = "library.lua", data = {source = [[
                return {fold = function(_, _, _, _, _, to_seq)
                    return {last_seq = to_seq, reindex_job = "fixture reindex"}
                end}
            ]]}})
            changes:create({id = jobs, kind = "library.lua", data = {source = [[
                return {wake_job = function()
                    return nil, errors.new({kind = errors.UNAVAILABLE, retryable = true,
                        message = "fixture wake unavailable", details = {code = "fixture_wake_failed"}})
                end}
            ]]}})
            changes:create({id = target, kind = source.kind, data = data})
            assert(changes:apply())
            local result, err = funcs.call(target, {thread_id = uuid.v4(), range = {to_seq = 1}})
            local cleanup = assert(registry.snapshot()):changes()
            cleanup:delete(target)
            cleanup:delete(jobs)
            cleanup:delete(fold)
            assert(cleanup:apply())
            test.is_nil(result)
            test.eq(assert(err):kind(), errors.UNAVAILABLE)
            test.is_true(err:retryable())
            test.eq(err:details().code, "fixture_wake_failed")
        end)
    end)
end

return {
    run = test.run_cases(define),
    configuration = test.run_cases(configuration),
    publication = test.run_cases(publication),
    wake = test.run_cases(wake),
}
