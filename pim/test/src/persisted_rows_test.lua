-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")
local registry = require("registry")
local test = require("test")

local CONFIG = "kickside.pim.persist:config"

local function define()
    test.describe("database access", function()
        test.it("uses the installed database target for a catalog round trip", function()
            test.eq(assert(registry.get(CONFIG)).meta.db_id, "app:db")
            local h = fixture.catalog({ bare = true })
            test.eq(assert(h.call("get_catalog", {})).catalog_id, h.id)
        end)

        test.it("reports catalog existence before and after creation", function()
            local h = fixture.catalog({ bare = true })
            test.eq(assert(h.call("get_catalog", {})).catalog_id, h.id)
            local absent, err = h.executor:call("app:pim_call", { op = "get_catalog", catalog_id = h.id .. "-missing" })
            test.is_nil(absent)
            test.eq(assert(err):kind(), errors.NOT_FOUND)
        end)


    end)


end
return { run = test.run_cases(define) }
