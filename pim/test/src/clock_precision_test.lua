-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local time = require("time")
local clock = require("clock")
local consts = require("consts")
local database = require("database")
local maintenance_repo=require("maintenance_repo")
local persist_types = require("persist_types")
local function define()
    test.describe("command deadlines", function()
        test.it("returns a typed error for a malformed instant", function()
            local expiry, err = clock.after("not an instant", 1)
            test.is_nil(expiry)
            test.not_nil(err)
            test.eq(err:kind(), errors.INVALID)
            test.eq(err:details().code, "invalid_instant")
        end)
        test.it("stores millisecond retention checkpoints without narrowing them",function()
            local db=assert(database.open())
            local before=assert(maintenance_repo.position(db))
            local deadline=clock.millis()+86400000
            local advanced,err=maintenance_repo.advance(db,{catalog_id="",inclusive=0,product_after="",deadline_ms=deadline})
            local saved=advanced and assert(maintenance_repo.position(db)) or nil
            local changed=-1
            local quiet_err:error?=nil
            if saved then
                local measured={execute=function(_self:unknown,statement:string,params:persist_types.SqlParams)
                    local result,qerr=db:execute(statement,params)
                    if result then changed=tonumber(result.rows_affected) :: integer end
                    return result,qerr
                end} :: persist_types.Executor
                local _,advance_err=maintenance_repo.advance(measured,saved)
                quiet_err=advance_err
            end
            local _,restore_err=maintenance_repo.advance(db,before)
            assert(db:release())
            test.is_nil(err,tostring(err))
            test.is_nil(restore_err,tostring(restore_err))
            test.eq(saved.deadline_ms,deadline)
            test.is_nil(quiet_err,tostring(quiet_err))
            test.eq(changed,0,"unchanged checkpoints do not rewrite their row")
        end)
        test.it("advertises only the command deadline this module enforces", function()
            test.eq(consts.LIMITS.command_deadline_ms, 5000)
            test.is_nil(consts.LIMITS.read_deadline_ms)
        end)
        test.it("passes the same instant to Core that the command compares locally", function()
            local deadline = clock.deadline(5000)
            local instant, err = time.parse(time.RFC3339, deadline.at)
            test.is_nil(err, tostring(err))
            test.eq(instant:unix_nano(), deadline.ns)
        end)
    end)
end
return { run = test.run_cases(define) }
