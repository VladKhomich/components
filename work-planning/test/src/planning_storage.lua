-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry = require("registry")
local sql = require("sql")
local test = require("test")

local PLANNING = "kickside.work.planning"
local MIGRATION = PLANNING .. ".migrations:01_planning"

return { run = test.run_cases(function()
    test.describe("Planning storage installation", function()
        test.it("declares one Planning migration on the database selected by the host", function()
            local ids = {}
            for _, entry in ipairs(assert(registry.find({ ["meta.type"] = "migration" }))) do
                local id = tostring(entry.id)
                if id:sub(1, #PLANNING + 1) == PLANNING .. "." then
                    ids[#ids + 1] = id
                    test.eq(entry.meta.target_db, "app:db")
                end
            end
            test.eq(#ids, 1)
            test.eq(ids[1], MIGRATION)
        end)

        test.it("uses the app binding for database configuration and access", function()
            local requirement = assert(registry.get(PLANNING .. ":target_db"))
            test.is_nil(requirement.data.default)
            test.eq(assert(registry.get(PLANNING .. ":db_config")).meta.db_id, "app:db")
            local access = assert(registry.get(PLANNING .. ".security:db_access"))
            test.eq(access.data.policy.resources, "app:db")
        end)

        test.it("owns its capacity foreign key without a dependency on Work items", function()
            local db = assert(sql.get("app:db"))
            local statement = [[
                SELECT conrelid::regclass::text AS child, confrelid::regclass::text AS parent
                FROM pg_constraint WHERE contype = 'f' AND conrelid IN (
                    to_regclass('kickside_work_planning_sprint'),
                    to_regclass('kickside_work_planning_capacity_sprint'),
                    to_regclass('kickside_work_planning_capacity')
                )
            ]]
            if db:type() == sql.type.SQLITE then
                statement = [[
                    SELECT DISTINCT name AS child, fk."table" AS parent
                    FROM sqlite_schema, pragma_foreign_key_list(name) fk
                    WHERE name IN ('kickside_work_planning_sprint', 'kickside_work_planning_capacity_sprint',
                        'kickside_work_planning_capacity')
                ]]
            end
            local rows, err = db:query(statement)
            assert(db:release())
            assert(rows, tostring(err))
            test.eq(#rows, 1)
            test.eq(rows[1].child, "kickside_work_planning_capacity")
            test.eq(rows[1].parent, "kickside_work_planning_capacity_sprint")
        end)
    end)
end) }
