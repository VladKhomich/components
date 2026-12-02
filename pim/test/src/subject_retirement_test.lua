-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test=require("test")
local contract = require("contract")
local member_scope = require("member_scope")
local fixture=require("fixture")
local funcs=require("funcs")
local security=require("security")
local registry=require("registry")
local scoped=require("scoped")
local retention = require("retention")
local trash_fixture = require("trash_fixture")
local database = require("database")
local maintenance_repo = require("maintenance_repo")
local faults = require("faults")
local job_wait = require("job_wait")
local time = require("time")
local DAY = retention.DAY

local function subject_reader(h)
    local definition = assert(contract.get("kickside.core:threads"))
    local scoped = assert(assert(definition:with_actor(h.actor)):with_scope(assert(member_scope.resolve(h.actor))))
    local threads = assert(scoped:open())
    return function(name)
        return tonumber(assert(threads:find({ thread_id = h.id, subject = name })).subject_version) or 0
    end
end

local function tombstones(h, now)
    return assert(database.with_db(function(db)
        return maintenance_repo.tombstones(db, h.id, retention.at(now), 100)
    end))
end

local function define()
    test.describe("permanent product subject retirement", function()
        test.it("retires bounded product and release pages and preserves live and reusable term subjects", function()
            local h = fixture.catalog()
            assert(h.call("apply_schema", { declaration = {
                policy = { trash_days = 1, tombstone_days = 1 },
                channels = { { id = "web", requirements = {} } },
            } }))
            local create = {}
            for i = 1, 41 do create[i] = { product = { sku = "retire-" .. i }, create = {} } end
            local made = assert(h.call("apply", { items = create }))
            local release, remove = {}, {}
            for i, item in ipairs(made.outcomes) do
                test.eq(item.outcome, "created")
                release[i] = { product = { id = item.product_id }, expect_version = 1, channels = { "web" } }
                if i <= 40 then remove[i] = { product = release[i].product, expect_version = 1, delete = true } end
            end
            local published = assert(h.call("release", { items = release }))
            for _, item in ipairs(published.outcomes) do test.eq(item.outcome, "released") end
            assert(h.call("apply", { items = remove }))
            local term = { vocabulary = "colors", code = "clay" }
            assert(h.call("apply", { items = { { term = term, retired = true } } }))
            local subject = subject_reader(h)
            local reusable = subject("t:colors:clay")
            local keeper = release[41].product.id
            test.is_true(subject("r:" .. keeper) > 0, "the keeper has a release subject")
            local purged_at = time.now():unix() + 2 * DAY
            retention.drain(purged_at)
            test.is_true(assert(h.call("settle", {})).done)
            local expires = purged_at + DAY + 1
            test.eq(#tombstones(h, expires), 40)
            for _, item in ipairs(remove) do
                test.is_true(subject("p:" .. item.product.id) > 0)
                test.is_true(subject("r:" .. item.product.id) > 0)
            end

            local remaining, cursor = 40, nil
            repeat
                local pass = retention.pass(expires, nil, cursor)
                cursor = pass.cursor
                local count = #tombstones(h, expires)
                if count ~= remaining then
                    test.is_true(count < remaining and count >= remaining - 12, "retirement charges four rows per tombstone")
                    remaining = count
                end
            until remaining == 0 or not pass.needs_continue
            test.eq(remaining, 0)
            for _, item in ipairs(remove) do
                test.eq(subject("p:" .. item.product.id), 0)
                test.eq(subject("r:" .. item.product.id), 0)
            end
            test.eq(subject("p:" .. keeper), 1)
            test.is_true(subject("r:" .. keeper) > 0, "the keeper has a release subject")
            test.eq(subject("t:colors:clay"), reusable)
            local reused = assert(h.call("apply", { items = { { term = term, labels = { en = "Reused" }, retired = false } } }))
            test.eq(reused.outcomes[1].outcome, "updated")
            test.eq(subject("t:colors:clay"), reusable + 1)
        end)

        test.it("retires the release producer after the model tombstone expires", function()
            local h = fixture.catalog()
            fixture.boot(h)
            assert(h.call("apply_schema", { declaration = { policy = { trash_days = 1, tombstone_days = 1 } } }))
            local model = assert(h.call("get", { product = { sku = "RDG" } })).product
            local queued = assert(h.call("release", { items = { { product = { id = model.product_id }, expect_version = model.version } } }))
            test.eq(job_wait.settled(assert(queued.outcomes[1].job_id), 30).status, "done")
            local subject = subject_reader(h)
            local producer = "model-release:" .. model.product_id
            test.is_true(subject(producer) > 0)
            for _, sku in ipairs({ "RDG-moss-40", "RDG-moss-41", "RDG-moss-42", "RDG-slate-40",
                "RDG-slate-41", "RDG-slate-42", "RDG-moss", "RDG-slate", "RDG" }) do
                trash_fixture.trash(h, sku)
            end
            local purged_at = time.now():unix() + 2 * DAY
            retention.drain(purged_at)
            test.is_true(assert(h.call("settle", {})).done)
            test.eq(assert(trash_fixture.product(h, model.product_id)).state, "purged")
            test.is_true(subject(producer) > 0)
            retention.drain(purged_at + DAY + 1)
            test.is_nil(trash_fixture.product(h, model.product_id))
            test.eq(subject(producer), 0)
            test.eq(subject("p:" .. model.product_id), 0)
        end)

        test.it("keeps the tombstone after an ambiguous retirement and resumes when subjects are already gone", function()
            local h = fixture.catalog()
            assert(h.call("apply_schema", { declaration = { policy = { trash_days = 1, tombstone_days = 1 } } }))
            assert(h.call("apply", { items = { { product = { sku = "ambiguous" }, create = {} } } }))
            local id = trash_fixture.trash(h, "ambiguous")
            local purged_at = time.now():unix() + 2 * DAY
            retention.drain(purged_at)
            test.is_true(assert(h.call("settle", {})).done)
            local expires = purged_at + DAY + 1
            test.eq(tombstones(h, expires)[1].product_id, id)
            faults.arm(h.id, "retirement_reply")
            local blocked, cursor
            repeat
                local pass = retention.pass(expires, nil, cursor)
                cursor = pass.cursor
                for _, item in ipairs(pass.blocked) do
                    if item.component_id == h.id then blocked = item.error end
                end
            until blocked or not pass.needs_continue
            test.not_nil(tostring(assert(blocked, "retirement sweep did not report the ambiguous response")):find("fixture lost the retirement response", 1, true))
            test.eq(assert(trash_fixture.product(h, id)).state, "purged")
            test.eq(subject_reader(h)("p:" .. id), 0)
            retention.drain(expires)
            test.is_nil(trash_fixture.product(h, id))
        end)

        test.it("keeps retirement authority exclusively in the exact-class retention owner scope",function()
            local policy=assert(security.policy("kickside.pim.security:subject_retirement"))
            local actor=security.new_actor("probe",{})
            test.eq(policy:evaluate(actor,"threads.subjects.retire","pim.catalog"),"allow")
            test.eq(policy:evaluate(actor,"threads.subjects.retire","work.board"),"undefined")
            local entry=assert(registry.get("kickside.pim.security:subject_retirement"))
            test.is_true(entry.meta.private);test.is_true(entry.meta.service_only)
            local members=assert(security.named_scope("kickside.security.groups:members"))
            test.is_false(members:contains("kickside.pim.security:subject_retirement"))
            local owner=assert(registry.get("kickside.pim.jobs:owner"))
            local found=false
            for _,id in ipairs(owner.data.security.policies) do if id=="kickside.pim.security:subject_retirement" then found=true end end
            test.is_true(found)
            local member=scoped.member()
            local h=scoped.catalog(member)
            local executor=funcs.new():with_actor(member.actor):with_scope(member.scope:with(assert(security.policy("app:retirement_probe_call"))))
            local out,err=executor:call("app:retirement_member_call",{catalog_id=h.id})
            test.is_nil(out);test.not_nil(err);test.eq(err:kind(),errors.PERMISSION_DENIED)
            test.not_nil(tostring(err):find("subject retirement denied",1,true),tostring(err))
        end)
    end)
end
return {run=test.run_cases(define)}
