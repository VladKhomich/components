-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local registry = require("registry")
local database = require("database")
local board_fold = require("board_fold")
local item_repo = require("item_repo")
local domain = require("domain")
local storage = require("storage")

local function define()
    test.describe("activated model seams", function()
        test.it("replays the same findings after the plugin guard is removed", function()
            local d = fixture.declaration(fixture.fresh_prefix())
            d.plugins = { { use = "app:model_plugin" }, { use = "app:work_plugin" } }
            d.processes[1].states[2] = { id = "done", category = "completed" }
            d.processes[1].transitions = { { id = "finish", from = { "open" }, to = "done", guards = { "app:model_guard" } } }
            d.processes[1].states[1].invariants = { "app:model_guard" }
            local h = fixture.board({ declaration = d })
            local item = steps.create(h, "task", { estimate = 1 })
            local events = steps.events(h) :: { storage.RawEvent }
            local events_head = events[#events].seq :: integer
            local replay_board = fixture.board({ bare = true })
            local function replay(): ({ domain.Finding }?, error?)
                return database.with_db(function(db, dialect): ({ domain.Finding }?, error?)
                    local tx, begin_err = db:begin()
                    if begin_err or not tx then return nil, begin_err end
                    local _, err = board_fold.fold(tx, dialect, 100, replay_board.id, events, events_head, 5000)
                    local projected: domain.Item?, read_err: error?
                    if not err then projected, read_err = item_repo.get(tx, replay_board.id, item) end
                    local _, rollback_err = tx:rollback()
                    return projected and projected.findings, err or read_err or rollback_err
                end)
            end
            local installed = assert(replay())
            local current = assert(registry.current_version())
            local changes = assert(registry.snapshot()):changes()
            changes:delete("app:model_guard")
            assert(changes:apply())
            local findings, err = replay()
            assert(registry.apply_version(current))
            test.is_nil(err)
            test.eq(findings and findings[1] and findings[1].code, "estimate_required")
            test.eq(findings and findings[1].message, installed[1].message)
        end)
    end)
end
return { run = test.run_cases(define) }
