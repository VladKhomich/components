-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fs = require("fs")
local test = require("test")
local steps = require("steps")
local fixture = require("fixture")
local json = require("json")
local uuid = require("uuid")
local sql = require("sql")
local jobs = require("jobs")

type Map = { [string]: unknown }

local version = steps.version

local function define()
    test.describe("portability", function()
        for _, bound in ipairs({
            { name = "an overlong line", tail = "x" .. string.rep(" ", 1048576) .. "\n" },
            { name = "too many lines", tail = string.rep("\n", 1000) },
        }) do
            test.it("refuses a product chunk with " .. bound.name .. " before decoding", function()
                local target = fixture.catalog({ bare = true })
                local path = "line-limit-" .. target.id
                local storage = assert(fs.get("app:exports"))
                assert(storage:mkdir(path))
                assert(storage:mkdir(path .. "/data"))
                assert(storage:writefile(path .. "/data/schema.json", "{}"))
                assert(storage:writefile(path .. "/data/terms.jsonl", ""))
                assert(storage:writefile(path .. "/data/products-000001.jsonl", "malformed\n" .. bound.tail))
                local result = assert(target.call("portable", { method = "import_into",
                    args = { storage_id = "app:exports", path = path } }))
                test.is_false(result.success)
                test.eq(result.kind, errors.INVALID)
                test.eq(result.details.code, "import_chunk_limit")
            end)
        end

        test.it("propagates a file-existence refusal instead of treating the product chunk as absent", function()
            local target = fixture.catalog({ bare = true })
            local result = assert(target.call("portable", { method = "import_into",
                args = { storage_id = "app:refused_import", path = "sample" } }))
            test.is_false(result.success, json.encode(result))
            test.eq(result.kind, errors.PERMISSION_DENIED)
            test.not_nil(tostring(result.error):find("products-000001.jsonl", 1, true))
        end)

        test.it("imports every term across several batches before returning", function()
            local target = fixture.catalog({ bare = true })
            local policy = { job_batches = 1, import_rows = 200 }
            assert(target.call("apply_schema", { declaration = { policy = policy } }))
            local path = "term-pages-" .. target.id
            local storage = assert(fs.get("app:exports"))
            assert(storage:mkdir(path))
            assert(storage:mkdir(path .. "/data"))
            assert(storage:writefile(path .. "/data/schema.json",
                json.encode({ policy = policy, vocabularies = { { code = "stream" } } })))
            local lines = {}
            for n = 1, 401 do
                lines[n] = json.encode({ vocabulary = "stream", code = string.format("term-%03d", n),
                    labels = { en = "Term " .. n } })
            end
            assert(storage:writefile(path .. "/data/terms.jsonl", table.concat(lines, "\n")))
            local request = { method = "import_into", args = { storage_id = "app:exports", path = path } }
            local result = assert(target.call("portable", request))
            test.is_true(result.success, json.encode(result))

            local exported = assert(target.call("portable", { method = "export",
                args = { storage_id = "app:exports", path = path .. "-roundtrip" } }))
            test.is_true(exported.success, json.encode(exported))
            test.eq(exported.manifest.counts.terms, #lines)
            local restored = assert(storage:readfile(path .. "-roundtrip/data/terms.jsonl"))
            local n = 0
            for line in restored:gmatch("[^\n]+") do
                n = n + 1
                local term = assert(json.decode(line))
                test.eq(term.code, string.format("term-%03d", n))
                test.eq(term.labels.en, "Term " .. n)
            end
            test.eq(n, #lines)
        end)

        test.it("replays a completed import with the same rows and without a worker",function()
            local source=fixture.catalog()
            test.eq(steps.one(source,{product={sku="ONCE"},create={}}).outcome,"created")
            local path="resume-"..source.id
            assert(source.call("portable",{method="export",args={storage_id="app:exports",path=path}}).success)
            local target=fixture.catalog({bare=true})
            local args={storage_id="app:exports",path=path}
            local first=assert(target.call("portable",{method="import_into",args=args}))
            test.is_true(first.success,json.encode(first))
            local again=assert(target.call("portable",{method="import_into",args=args}))
            test.is_true(again.success,json.encode(again))
            test.eq(json.encode(again.id_map.rows.pim_product),json.encode(first.id_map.rows.pim_product))
            local item = assert(steps.get(target, "ONCE")).product
            local original = assert(steps.get(source, "ONCE")).product
            test.eq(first.id_map.rows.pim_product[original.product_id], item.product_id)
            test.eq(assert(target.call("query", { count = true, limit = 1 })).total, 1)
            local queued = assert(jobs.list_owner_jobs({ kind = "component", id = target.id },
                { job_type = "kickside.pim.jobs:import" }))
            test.eq(#queued, 0)
        end)
        test.it("resumes import after a committed product chunk",function()
            local source=fixture.catalog()
            local applied, err = source.call("apply", { items = {
                { product = { sku = "RESUME-A" }, create = {} },
                { product = { sku = "RESUME-B" }, create = {} },
            } })
            test.is_nil(err, tostring(err))
            test.is_true(assert(applied).applied)
            local path="partial-"..source.id
            assert(source.call("portable",{method="export",args={storage_id="app:exports",path=path}}).success)
            local storage=assert(fs.get("app:exports"))
            local first_file = path .. "/data/products-000001.jsonl"
            local first_line, saved = assert(assert(storage:readfile(first_file)):match("^([^\n]+\n)([^\n]+\n)$"))
            local first = assert(json.decode(first_line))
            local second = assert(json.decode(saved))
            assert(storage:writefile(first_file, first_line))
            local file=path.."/data/products-000002.jsonl"
            assert(storage:writefile(file,"42"))
            local target=fixture.catalog({bare=true})
            local args={storage_id="app:exports",path=path}
            local stopped=assert(target.call("portable",{method="import_into",args=args}))
            test.is_false(stopped.success)
            test.eq(stopped.kind, errors.INVALID, json.encode(stopped))
            test.eq(stopped.details.code, "invalid_request")
            local committed = assert(steps.get(target, first.sku)).product.product_id
            local queued = assert(jobs.list_owner_jobs({ kind = "component", id = target.id },
                { job_type = "kickside.pim.jobs:import" }))
            test.eq(#queued, 0)
            test.eq(assert(target.call("query", { count = true, limit = 1 })).total, 1)
            assert(storage:writefile(file, saved, { atomic = true }))
            local resumed=assert(target.call("portable",{method="import_into",args=args}))
            test.is_true(resumed.success,json.encode(resumed))
            test.eq(resumed.id_map.rows.pim_product[first.product_id], committed)
            local restored = assert(steps.get(target, second.sku)).product.product_id
            test.eq(resumed.id_map.rows.pim_product[second.product_id], restored)
            test.eq(assert(target.call("query", { count = true, limit = 1 })).total, 2)
            local other=target.call("portable",{method="import_into",args={storage_id="app:exports",path="resume-"..source.id}})
            test.is_false(other.success)
        end)
        test.it("exports a catalog and imports it into a new one with sources and references", function()
            local src = fixture.catalog()
            fixture.boot(src)
            local target = src.call("get", { product = { sku = "RDG-slate-40" } }).product.product_id
            src.call("apply", { source = "pricing", items = { { product = { sku = "RDG" }, seq = 1, set = { { attr = "pricing.retail", value = "189.00" } } } } })
            src.call("apply", { items = { { product = { sku = "RDG" }, expect_version = version(src, "RDG"),
                set = { { attr = "core.related", value = { { ref = { "product", target } } } } },
                clear = { { attr = "marketing.tagline", ctx = { channel = "marketplace", locale = "de" } } } } } })
            local path = "export-" .. uuid.v4()
            local exported, eerr = src.call("portable", { method = "export", args = { storage_id = "app:exports", path = path } })
            test.is_nil(eerr)
            test.eq(exported.success, true, json.encode(exported))
            test.eq(exported.manifest.counts.products, 9)

            local dst = fixture.catalog({ bare = true })
            local imported, ierr = dst.call("portable", { method = "import_into", args = { storage_id = "app:exports", path = path, id_map = {} } })
            test.is_nil(ierr)
            test.eq(imported.success, true, json.encode(imported))
            local map = imported.id_map.rows.pim_product
            test.not_nil(map[target])

            local root = dst.call("get", { product = { sku = "RDG" }, context = { locale = "de", channel = "marketplace" } })
            test.eq(root.values["core.name"].value, "Ridgeline Wanderstiefel")
            test.eq(root.values["pricing.retail"].source, "pricing")
            test.eq(root.values["core.related"].value[1].ref[2], map[target])
            test.eq(root.values["marketing.tagline"].state, "cleared")
            local item = dst.call("get", { product = { sku = "RDG-moss-41" } })
            test.eq(item.values["core.size"].value, 41)
            test.eq(item.values["core.color"].value.ref[2], "colors:moss")
            test.eq(#dst.call("query", { where = { field = "core.color", op = "eq", value = "slate" } }).items, 3)
            local terms = dst.call("apply", { items = { { term = { vocabulary = "categories", code = "hiking" }, parent = "footwear", labels = { en = "Hiking boots" } } } })
            test.eq(terms.outcomes[1].outcome, "unchanged")
        end)

        test.it("carries plugin choices and adopted scopes into the imported catalog", function()
            local src = fixture.catalog()
            local _, aerr = src.call("apply_schema", { declaration = {
                plugins = { { use = "app:shelf_plugin" }, { use = "app:seam_fixture" } },
                scopes = { "app:stock_scope" } } , plugin_configs = { ["app:shelf_plugin"] = { location = "WH4" } } })
            test.is_nil(aerr)
            local path = "export-" .. uuid.v4()
            local exported = src.call("portable", { method = "export", args = { storage_id = "app:exports", path = path } })
            test.eq(exported.success, true, json.encode(exported))
            local dst = fixture.catalog({ bare = true })
            local imported = dst.call("portable", { method = "import_into", args = { storage_id = "app:exports", path = path, id_map = {} } })
            test.eq(imported.success, true, json.encode(imported))
            local schema = dst.call("get_schema", {})
            local shelf = fixture.plugins(dst)["app:shelf_plugin"]
            test.is_true(shelf.active)
            test.eq(shelf.config.location, "WH4")
            test.eq(fixture.plugin_entry(dst, "app:shelf_plugin").schema.digest, fixture.plugin_entry(src, "app:shelf_plugin").schema.digest)
            test.eq(schema.attributes["shelf.bin"].plugin, "app:shelf_plugin")
            test.is_true(schema.scopes["app:stock_scope"] == true)
        end)

        test.it("resolves provider plugin fields on the target and fails loudly when its store lacks them", function()
            local src = fixture.catalog()
            fixture.boot(src)
            local db = assert(sql.get("app:db"))
            assert(db:execute("CREATE TABLE IF NOT EXISTS pim_test_plugin_fields (owner_id TEXT NOT NULL, code TEXT NOT NULL, type TEXT NOT NULL, idx TEXT NOT NULL)", {}))
            assert(db:execute("INSERT INTO pim_test_plugin_fields (owner_id, code, type, idx) VALUES ($1, 'weight', 'kickside.pim.types:number', 'number')", { src.id }))
            db:release()
            test.is_nil((select(2, src.call("apply_schema", { declaration = { plugins = { { use = "app:dynamic_plugin" } } } }))))
            local set = src.call("apply", { items = { { product = { sku = "DYN-1" }, create = {}, set = { { attr = "dynamic.weight", value = "12" } } } } })
            test.eq(set.outcomes[1].outcome, "created", json.encode(set))
            local path = "export-" .. uuid.v4()
            test.eq(src.call("portable", { method = "export", args = { storage_id = "app:exports", path = path } }).success, true)

            local bare = fixture.catalog({ bare = true })
            local failed = bare.call("portable", { method = "import_into", args = { storage_id = "app:exports", path = path, id_map = {} } })
            test.eq(failed.success, false, json.encode(failed))
            test.is_true(tostring(failed.error):find("dynamic.weight", 1, true) ~= nil, tostring(failed.error))

            local dst = fixture.catalog({ bare = true })
            local db2 = assert(sql.get("app:db"))
            assert(db2:execute("INSERT INTO pim_test_plugin_fields (owner_id, code, type, idx) VALUES ($1, 'weight', 'kickside.pim.types:number', 'number')", { dst.id }))
            db2:release()
            local imported = dst.call("portable", { method = "import_into", args = { storage_id = "app:exports", path = path, id_map = {} } })
            test.eq(imported.success, true, json.encode(imported))
            local view = dst.call("get_schema", {})
            test.eq(view.attributes["dynamic.weight"].plugin, "app:dynamic_plugin")
            test.eq(dst.call("get", { product = { sku = "DYN-1" } }).values["dynamic.weight"].value.m, 12)
        end)
    end)

    test.describe("portability", function()
        test.it("requires catalog read access before exporting data", function()
            local h = fixture.catalog()
            local admin, admin_id = fixture.user(h)
            assert(h.call("grant", { subject_id = admin_id, mask = 8 }))
            local result, err = admin("portable", {
                method = "export", args = { storage_id = "app:exports", path = "admin-only-" .. h.id },
            })
            test.is_nil(err, tostring(err))
            test.is_false(result.success)
            test.eq(result.kind, errors.PERMISSION_DENIED)
            test.eq(result.details.code, "catalog_access_denied")
        end)
        test.it("reports malformed imported declarations as nonretryable invalid requests", function()
            local h = fixture.catalog()
            local path = "malformed-" .. uuid.v4()
            local storage = assert(fs.get("app:exports"))
            assert(storage:mkdir(path))
            assert(storage:mkdir(path .. "/data"))
            assert(storage:writefile(path .. "/data/schema.json", "42"))
            local out, err = h.call("portable", { method = "import_into", args = { storage_id = "app:exports", path = path } })
            test.is_nil(err)
            test.is_false(out.success)
            test.eq(out.kind, errors.INVALID)
            test.eq(out.details.code, "invalid_request")
            test.is_false(out.retryable)
        end)
    end)

end

return { run = test.run_cases(define) }
