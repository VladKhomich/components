-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local database = require("database")
local notifier = require("notifier")
local security = require("security")

local TOPIC = "fixture.refuse_retention"

local function refuse(actor_id)
    assert(database.with_db(function(db)
        return db:execute("INSERT INTO mail_realtime_fixture (topic,subject,data,observed) VALUES ($1,$2,'','')",
            {TOPIC, actor_id})
    end))
    return function()
        assert(database.with_db(function(db)
            return db:execute("DELETE FROM mail_realtime_fixture WHERE topic=$1 AND subject=$2", {TOPIC, actor_id})
        end))
    end
end

local function notify(change)
    local actor, err = security.actor()
    if err then return nil, err end
    if actor then
        local rows, read_err = database.with_db(function(db)
            return db:query("SELECT subject FROM mail_realtime_fixture WHERE topic=$1 AND subject=$2", {TOPIC, actor:id()})
        end)
        if read_err then return nil, read_err end
        if rows[1] then
            return nil, errors.new({kind = errors.UNAVAILABLE, retryable = true, message = "Fixture refuses retention notice",
                details = {code = "fixture_retention_refused"}})
        end
    end
    return notifier.notify(change)
end

return {notify = notify, refuse = refuse}
