-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local db = require("db")
local defaults = require("defaults")
local funcs = require("funcs")
local limits = require("limits")
local registry = require("registry")
local security = require("security")
local sql = require("sql")

local CONFIG = "kickside.work.persist:config"

local function database_probe(input: { connection: boolean, native: boolean }): (unknown, error?)
    if input.connection then
        if input.native then return sql.get(assert(db.db_id())) end
        return db.open()
    end
    if input.native then return registry.get(CONFIG) end
    return db.db_id()
end

return { database_probe = database_probe, run = test.run_cases(function()
    test.describe("Work native errors", function()
        test.it("returns a native error when the operational settings read has no result", function()
            local namespace = defaults.namespace
            defaults.namespace = function() return nil, nil end
            local ok, settings, err = pcall(limits.read)
            defaults.namespace = namespace

            test.is_true(ok)
            test.is_nil(settings)
            test.eq(assert(err):kind(), errors.INTERNAL)
            test.eq(err:details().code, "settings_missing")
        end)

        test.it("preserves permission denials from database configuration and connection lookup", function()
            local actor = assert(security.new_actor("system:work-database-probe", {}))
            local scope = assert(security.new_scope({})):with(assert(security.policy("app:work_database_probe_call")))
            for _, connection in ipairs({ false, true }) do
                local frame = connection and scope:with(assert(security.policy("kickside.work.security:database_config"))) or scope
                local executor = funcs.new():with_actor(actor):with_scope(frame)
                local _, native = executor:call("app:work_database_probe", { connection = connection, native = true })
                local value, err = executor:call("app:work_database_probe", { connection = connection, native = false })

                test.is_nil(value)
                test.eq(assert(native):kind(), errors.PERMISSION_DENIED)
                test.eq(assert(err):kind(), native:kind())
                test.eq(err:retryable(), native:retryable())
            end
        end)
    end)
end) }
