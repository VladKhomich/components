-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")
local json = require("json")
local registry = require("registry")
local scoped = require("scoped")
local steps = require("steps")
local test = require("test")
local jobs = require("jobs")
local job_wait = require("job_wait")
local types = require("types")
local catalog_fixture = require("catalog_fixture")
local base64 = require("base64")
local hash = require("hash")
local http_client = require("http_client")
local funcs = require("funcs")
local uuid = require("uuid")
local asset_repo = require("asset_repo")
local database = require("database")
local retention = require("retention")
local trash_fixture = require("trash_fixture")
local time = require("time")

type Map = { [string]: unknown }

local function call(h: fixture.Handle, op: string, request: unknown): Map
    local out, err = h.call(op, request)
    assert(out and not err, op .. ": " .. tostring(err) .. " " .. json.encode(err and err:details() or {}))
    return out :: Map
end

local function refused(h: fixture.Handle, op: string, request: unknown, kind: string, code: string?): error
    local out, err = h.call(op, request)
    test.is_nil(out)
    local problem = assert(err)
    test.eq(problem:kind(), kind, tostring(problem))
    if code then test.eq(problem:details().code, code, tostring(problem)) end
    return problem
end

local function catalog(session: scoped.Session?): fixture.Handle
    local h = session and scoped.catalog(session, true) or fixture.catalog({ bare = true })
    local declaration = assert(registry.get("app:full_schema")).data
    local request = { declaration = declaration, expected_generation = 1 }
    local plan = call(h, "plan_schema", request) :: types.SchemaPlanResult
    test.eq(plan.class, "additive")
    test.eq(#plan.refused, 0)
    test.eq(call(h, "apply_schema", request).generation, 2)
    local terms = call(h, "apply", { items = {
        { term = { vocabulary = "categories", code = "goods" }, labels = { en = "Goods" } },
        { term = { vocabulary = "categories", code = "boots" }, parent = "goods", labels = { en = "Boots", de = "Stiefel" } },
        { term = { vocabulary = "categories", code = "old" }, parent = "goods", retired = true },
        { term = { vocabulary = "finishes", code = "oak" }, labels = { en = "Oak" } },
        { term = { vocabulary = "finishes", code = "ash" }, labels = { en = "Ash" } },
    } })
    test.is_true(terms.applied, json.encode(terms))
    return h
end

local function edit(h: fixture.Handle, sku: string, patch: Map): types.Outcome
    patch.product = { sku = sku }
    patch.expect_version = steps.version(h, sku)
    return call(h, "apply", { items = { patch } }).outcomes[1] :: types.Outcome
end

local function outcome(result: types.Outcome, expected: string, code: string?)
    test.eq(result.outcome, expected, json.encode(result))
    if code then test.eq(assert(result.findings)[1].code, code, json.encode(result)) end
end

local function create(h: fixture.Handle, sku: string, entries: { types.ValueEntry }?): types.Outcome
    return steps.one(h, { product = { sku = sku }, create = { family = "standalone" }, set = entries })
end

local function release(h: fixture.Handle, sku: string, channels: { string }): types.Outcome
    return call(h, "release", { items = { { product = { sku = sku }, channels = channels,
        expect_version = steps.version(h, sku) } } }).outcomes[1] :: types.Outcome
end

local function snapshot(h: fixture.Handle, id: string?): types.ReleaseRecord
    return call(h, "get_release", { release_id = assert(id) }).release :: types.ReleaseRecord
end

local PNG = assert(base64.decode("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jk9sAAAAASUVORK5CYII="))

local function send_media(session: scoped.Session, method: string, path: string, body: string?, content_type: string?)
    return assert(http_client.request(method, scoped.api_url() .. path, {
        body = body, headers = {Authorization = "Bearer " .. session.token, ["Content-Type"] = content_type},
    }))
end

local function upload(session: scoped.Session, filename: string, mime: string, bytes: string): string
    local boundary = "pim-media-" .. uuid.v4()
    local body = "--" .. boundary .. '\r\nContent-Disposition: form-data; name="file"; filename="' .. filename .. '"'
        .. "\r\nContent-Type: " .. mime .. "\r\n\r\n" .. bytes .. "\r\n--" .. boundary .. "--\r\n"
    local response = send_media(session, "POST", "/uploads", body, "multipart/form-data; boundary=" .. boundary)
    test.is_true(response.status_code >= 200 and response.status_code < 300, response.body)
    local id = (assert(json.decode(response.body)) :: {uuid: string}).uuid
    assert(id, response.body)
    local queued = assert(jobs.list_owner_jobs({ kind = "user", id = session.id },
        { job_type = "kickside.uploads.service:process_job_proc" }, 1))
    local job = job_wait.settled(assert(queued[1]).id, 10)
    test.eq(job.status, "done", tostring(job.last_error))
    test.eq(send_media(session, "GET", "/uploads/" .. id .. "/raw").status_code, 200)
    return id
end

local function attach(h: fixture.Handle, id: string): string
    local asset = call(h, "adopt_asset", {upload_id = id}).asset :: types.Ref
    test.eq(asset.ref[1], "asset")
    return asset.ref[2]
end

local function media_value(id: string): types.ValueEntry
    return {attr = "item.packages", value = {{title = "Pack", details = {targets = {image = { ref = { "asset", id } }}}}}}
end

local function catalog_projection_inputs(): { {type: string, via: string} }
    for _, declaration in ipairs(assert(registry.get("kickside.pim.binding:catalog")).meta.projections) do
        if declaration.kind == "kickside.pim:catalog_model" then
            local inputs = {}
            for _, event in ipairs(declaration.events.input) do
                inputs[#inputs + 1] = {type = event.type, via = "thread"}
            end
            return inputs
        end
    end
    error("catalog projection declaration missing")
end

local function media_cases()
    test.it("refuses an asset reference after the reap fence wins", function()
        local owner = scoped.member()
        local h = catalog(owner)
        local asset = attach(h, upload(owner, "reap-wins.png", "image/png", PNG))
        outcome(create(h, "FIRST-REFERENCE", {media_value(asset)}), "created")
        test.eq(send_media(owner, "GET", "/uploads/" .. asset .. "/raw").body, PNG)
        local before = assert(h.call("get_catalog", {})).last_event_seq
        local reaping = fixture.watch_thread(h, "assets", before)
        outcome(edit(h, "FIRST-REFERENCE", {unset = {{attr = "item.packages"}}}), "updated")
        retention.drain(time.now():unix())
        local seq = reaping()
        test.is_true(call(h, "settle", {}).done)
        local fenced = false
        for _, event in ipairs(fixture.events(h)) do
            if event.seq == seq and event.type == "kickside.pim.events:assets.reaping" then
                local schema = assert(registry.get(event.type)).data.schema
                test.is_true(json.validate(schema, event.body))
                fenced = event.body.ids[1] == asset
            end
        end
        test.is_true(fenced)
        outcome(create(h, "REAP-WINS", {media_value(asset)}), "invalid", "invalid_reference")
    end)

    test.it("preserves the bytes under retention when a reference wins", function()
        local owner = scoped.member()
        local h = catalog(owner)
        local asset = attach(h, upload(owner, "reference-wins.png", "image/png", PNG))
        outcome(create(h, "FIRST-REFERENCE", {media_value(asset)}), "created")
        outcome(create(h, "REFERENCE-WINS", {media_value(asset)}), "created")
        outcome(edit(h, "FIRST-REFERENCE", {unset = {{attr = "item.packages"}}}), "updated")
        retention.drain(time.now():unix())
        test.eq(send_media(owner, "GET", "/uploads/" .. asset .. "/raw").body, PNG)
        for _, event in ipairs(fixture.events(h)) do
            test.is_false(event.type == "kickside.pim.events:assets.reaping")
        end
    end)

    test.it("adopts media through the catalog cursor while other cursors of the same kind are paused", function()
        local owner = scoped.member()
        local h = catalog(owner)
        local inputs = catalog_projection_inputs()
        for _, address in ipairs({
            {projection_key = "default", cursor_key = "sibling"},
            {projection_key = "archive", cursor_key = "default"},
        }) do
            call(h, "register_catalog_projection", {inputs = inputs, projection_key = address.projection_key, cursor_key = address.cursor_key})
            local paused = call(h, "pause_plugin_projection", {kind = "kickside.pim:catalog_model",
                projection_key = address.projection_key, cursor_key = address.cursor_key})
            test.eq(paused.status, "paused")
        end
        local source = upload(owner, "sibling.png", "image/png", PNG)
        local asset = attach(h, source)
        test.eq(send_media(owner, "GET", "/uploads/" .. asset .. "/raw").body, PNG)
        for _, address in ipairs({
            {projection_key = "default", cursor_key = "sibling"},
            {projection_key = "archive", cursor_key = "default"},
        }) do
            local paused = call(h, "pause_plugin_projection", {kind = "kickside.pim:catalog_model",
                projection_key = address.projection_key, cursor_key = address.cursor_key})
            test.is_true(paused.already_paused)
        end
    end)

    test.it("requires the materialized reservation before copying a personal upload", function()
        local owner = scoped.member()
        local h = catalog(owner)
        local source = upload(owner, "reservation.png", "image/png", PNG)
        local current, previous = catalog_projection_inputs(), {}
        for _, input in ipairs(current) do
            if input.type ~= "kickside.pim.events:asset.reserved" and input.type ~= "kickside.pim.events:assets.reaping" then
                previous[#previous + 1] = input
            end
        end
        test.eq(#previous + 2, #current)
        call(h, "register_catalog_projection", {inputs = previous})
        refused(h, "adopt_asset", {upload_id = source}, errors.CONFLICT, "asset_reservation_unavailable")
        test.eq(catalog_fixture.count_rows("SELECT COUNT(*) AS n FROM kickside_pim_asset WHERE catalog_id=$1", {h.id}), 0)
        for _, event in ipairs(fixture.events(h)) do
            if event.type == "kickside.pim.events:asset.reserved" then
                test.eq(send_media(owner, "GET", "/uploads/" .. event.body.asset_id .. "/raw").status_code, 404)
            end
        end
        test.eq(send_media(owner, "GET", "/uploads/" .. source .. "/raw").body, PNG)

        call(h, "register_catalog_projection", {inputs = current})
        local asset = attach(h, source)
        test.eq(catalog_fixture.count_rows([[SELECT COUNT(*) AS n FROM kickside_pim_asset
            WHERE catalog_id=$1 AND asset_id=$2 AND adopting=0]], {h.id, asset}), 1)
        test.eq(send_media(owner, "GET", "/uploads/" .. asset .. "/raw").body, PNG)
    end)

    test.it("refuses a missing nested catalog asset as an invalid reference", function()
        local h = catalog()
        outcome(create(h, "MEDIA-MISSING", {media_value("missing")}), "invalid", "invalid_reference")
    end)

    test.it("schedules collection at a retention deadline after appending the reap fence", function()
        local h = catalog(scoped.member())
        refused(h, "adopt_asset", { upload_id = uuid.v4() }, errors.NOT_FOUND, "upload_not_found")
        local reservation
        for _, event in ipairs(fixture.events(h)) do
            if event.type == "kickside.pim.events:asset.reserved" then reservation = event.body end
        end
        local lease = assert(time.parse(time.RFC3339, assert(reservation).lease_until)):unix()
        local page = retention.pass(lease, { maintenance_catalogs = 1 },
            { catalog_id = h.id, inclusive = 1, product_after = "" })
        test.eq(page.catalogs, 1)
        test.eq(#page.blocked, 0)
        test.eq(page.deadline_ms, (lease + 2) * 1000)
        test.eq(page.cursor.pending, 0)
        test.eq(page.needs_continue, page.cursor.catalog_id ~= "")
        local reaping = false
        for _, event in ipairs(fixture.events(h)) do
            if event.type == "kickside.pim.events:assets.reaping" and event.body.ids[1] == reservation.asset_id then reaping = true end
        end
        test.is_true(reaping)
    end)

    test.it("defers cleanup through an adoption lease without blocking healthy retention", function()
        local owner = scoped.member()
        local blocked = catalog(owner)
        refused(blocked, "adopt_asset", { upload_id = uuid.v4() }, errors.NOT_FOUND, "upload_not_found")
        local reservation
        for _, event in ipairs(fixture.events(blocked)) do
            if event.type == "kickside.pim.events:asset.reserved" then reservation = event.body end
        end
        local lease = assert(time.parse(time.RFC3339, assert(reservation).lease_until)):unix()
        local function due(now)
            return assert(database.with_db(function(db)
                return asset_repo.due(db, blocked.id, 1, retention.at(now))
            end)).ids
        end
        test.eq(#due(lease - 1), 0)
        test.eq(due(lease)[1], reservation.asset_id)

        local healthy = fixture.catalog()
        assert(healthy.call("apply_schema", { declaration = { policy = { trash_days = 1 } } }))
        assert(healthy.call("apply", { items = { { product = { sku = "keep-going" }, create = {} } } }))
        local id = trash_fixture.trash(healthy, "keep-going")
        local partial, pending = blocked.call("deletable", {})
        if partial then test.is_false(partial.success) end
        local problem = assert(pending or (partial and partial.error))
        test.is_true(problem:retryable())
        test.is_true(problem:details().cleanup_pending)
        test.eq(problem:details().wait_for, "asset_adoption")
        test.is_true(problem:details().retry_after_ms > 0)
        test.eq(catalog_fixture.count_rows("SELECT COUNT(*) AS n FROM kickside_pim_asset WHERE catalog_id=$1", { blocked.id }), 1)

        local source = upload(owner, "catalog-delete.png", "image/png", PNG)
        local version = attach(blocked, source)
        test.eq(send_media(owner, "GET", "/uploads/" .. version .. "/raw").body, PNG)

        -- The fixture uses a short lease so the delete job can wait within the test.
        local deadline = time.now():unix() + 8
        assert(database.with_tx("shorten fixture adoption lease", function(tx)
            return tx:execute("UPDATE kickside_pim_asset SET due_at=$1 WHERE catalog_id=$2 AND asset_id=$3",
                { retention.at(deadline), blocked.id, reservation.asset_id })
        end))
        local deletion = call(blocked, "delete_component", {})
        test.is_true(deletion.cleanup_pending)
        test.is_false(deletion.deleted)
        test.eq(#assert(blocked.call("catalog_registrations", {})), 1)
        retention.drain(time.now():unix() + 2 * retention.DAY)
        test.is_true(assert(healthy.call("settle", {})).done)
        test.eq(assert(trash_fixture.product(healthy, id)).state, "purged")
        test.eq(catalog_fixture.count_rows([[SELECT COUNT(*) AS n FROM kickside_pim_asset
            WHERE catalog_id=$1 AND asset_id=$2]], { blocked.id, reservation.asset_id }), 1)

        local job = job_wait.settled(assert(deletion.job_id), 30)
        test.eq(job.status, "done", tostring(job.last_error))
        test.is_true(time.now():unix() >= deadline, "deletion waits for the adoption lease")
        test.eq(catalog_fixture.count_rows("SELECT COUNT(*) AS n FROM kickside_pim_asset WHERE catalog_id=$1", { blocked.id }), 0)
        test.eq(#assert(blocked.call("catalog_registrations", {})), 0)
        test.eq(send_media(owner, "GET", "/uploads/" .. version .. "/raw").status_code, 404)
        test.eq(send_media(owner, "GET", "/uploads/" .. source .. "/raw").body, PNG)
    end)

    test.it("collects replaced and deleted media after immutable releases lose their protection", function()
        local owner, reader = scoped.member(), scoped.member()
        local h = catalog(owner)
        local personal = upload(owner, "primary.png", "image/png", PNG)
        local first = attach(h, personal)
        local first_raw = "/uploads/" .. first .. "/raw"
        outcome(create(h, "MEDIA", {{attr = "item.category", value = "boots"}, media_value(first)}), "created")
        test.eq(send_media(reader, "GET", first_raw).status_code, 403)
        local grant = call(h, "grant", {subject_id = reader.id, mask = 1})
        test.is_true(grant.success, json.encode(grant))
        local live = assert(reader.call("get", {product = {sku = "MEDIA"}}, h.id)) :: types.GetResult
        local packs = (live.values["item.packages"].value :: unknown) :: {{details: {targets: {image: types.Ref}}}}
        test.eq(packs[1].details.targets.image.ref[2], first)
        local version_bytes = send_media(reader, "GET", first_raw)
        test.eq(version_bytes.status_code, 200, version_bytes.body)
        test.eq(version_bytes.body, PNG)
        test.eq(send_media(owner, "DELETE", "/uploads/" .. personal).status_code, 200)
        test.eq(send_media(reader, "GET", first_raw).body, PNG)

        local previous = release(h, "MEDIA", {"web"})
        outcome(previous, "released")
        local captured = snapshot(h, previous.release_id)
        local link = assert(assert(captured.snapshot.links)["asset:" .. first])
        test.eq(assert(link.data).checksum, hash.sha256(PNG))
        test.eq(assert(link.data).content_type, "image/png")
        test.eq(assert(link.data).size, #PNG)

        local replacement_bytes = PNG .. "replacement"
        local second = attach(h, upload(owner, "replacement.png", "image/png", replacement_bytes))
        test.is_true(first ~= second)
        outcome(edit(h, "MEDIA", {set = {media_value(second)}}), "updated")
        outcome(release(h, "MEDIA", {"web"}), "released")
        outcome(edit(h, "MEDIA", {unset = {{attr = "item.packages"}}}), "updated")
        test.eq(snapshot(h, previous.release_id).hash, captured.hash)
        test.eq(send_media(reader, "GET", first_raw).body, PNG)
        local second_raw = "/uploads/" .. second .. "/raw"
        test.eq(send_media(reader, "GET", second_raw).body, replacement_bytes)
        local reserved = false
        for _, event in ipairs(fixture.events(h)) do
            if event.type == "kickside.pim.events:asset.reserved" then
                test.is_true(json.validate(assert(registry.get(event.type)).data.schema, event.body))
                reserved = reserved or event.body.asset_id == first
            end
        end
        test.is_true(reserved)

        assert(h.call("apply_schema", { declaration = { policy = { audit_days = 1 } } }))
        outcome(edit(h, "MEDIA", { delete = true }), "updated")
        local expires = time.now():unix() + 2 * retention.DAY
        retention.drain(expires)
        test.is_true(assert(h.call("settle", {})).done)
        retention.drain(expires)
        test.eq(send_media(reader, "GET", first_raw).status_code, 404)
        test.eq(send_media(reader, "GET", second_raw).status_code, 404)
        test.eq(catalog_fixture.count_rows("SELECT COUNT(*) AS n FROM kickside_pim_asset WHERE catalog_id=$1", { h.id }), 0)
        catalog_fixture.delete(h)
        test.eq(#assert(h.call("catalog_registrations", {})), 0)
        local _, err = h.call("get_catalog", {})
        test.eq(assert(err):details().code, "catalog_not_found")
    end)

    test.it("refuses cross-catalog, foreign, wrong-type, oversized and deleted upload references", function()
        local owner, other = scoped.member(), scoped.member()
        local h, foreign = catalog(owner), catalog(other)
        local source = upload(owner, "photo.png", "image/png", PNG)
        local asset = attach(h, source)
        outcome(create(foreign, "FOREIGN", {media_value(asset)}), "invalid", "invalid_reference")
        refused(foreign, "adopt_asset", {upload_id = source}, errors.PERMISSION_DENIED, "asset_adoption_denied")
        outcome(create(h, "PERSONAL", {media_value(source)}), "invalid", "invalid_reference")

        local text_asset = attach(h, upload(owner, "notes.txt", "text/plain", "shoe notes"))
        outcome(create(h, "WRONG-TYPE", {media_value(text_asset)}), "invalid", "asset_media_type")
        local large = attach(h, upload(owner, "large.png", "image/png", PNG .. string.rep("x", 128)))
        outcome(create(h, "TOO-LARGE", {media_value(large)}), "invalid", "asset_too_large")

        test.eq(send_media(owner, "DELETE", "/uploads/" .. source).status_code, 200)
        refused(h, "adopt_asset", {upload_id = source}, errors.NOT_FOUND, "upload_not_found")
    end)
end

local function define()
    test.describe("full schema media", media_cases)
    test.describe("full schema agent tools", function()
        test.it("adopts a personal upload through the agent tool with catalog WRITE", function()
            local owner, member = scoped.member(), scoped.member(true)
            local h = catalog(owner)
            local source = upload(member, "agent-photo.png", "image/png", PNG)
            local tool_id = "kickside.pim.traits:adopt_asset"
            local meta = assert(registry.get(tool_id)).meta
            local input_schema = assert(json.decode(meta.input_schema))
            local request = {upload_id = source}
            test.is_true(json.validate(input_schema, request))
            test.is_false(json.validate(input_schema, {catalog_id = h.id}))
            test.is_false(json.validate(input_schema, {upload_id = "not-a-uuid"}))

            local executor = funcs.new():with_actor(member.actor):with_scope(member.scope):with_context({catalog_id = h.id})
            call(h, "grant", {subject_id = member.id, mask = 1})
            local denied, access_err = executor:call(tool_id, request)
            test.is_nil(denied)
            test.eq(assert(access_err):kind(), errors.PERMISSION_DENIED)

            call(h, "grant", {subject_id = member.id, mask = 3})
            local result, err = executor:call(tool_id, request)
            assert(result and not err, tostring(err))
            test.is_true(json.validate(assert(json.decode(meta.output_schema)), result))
            local asset = result.asset :: types.Ref
            test.eq(asset.ref[1], "asset")
            test.is_true(asset.ref[2] ~= source)
            local applied, apply_err = executor:call("kickside.pim.traits:apply", {items = {
                {product = {sku = "AGENT-MEDIA"}, create = {family = "standalone"}, set = {media_value(asset.ref[2])}},
            }})
            assert(applied and not apply_err, tostring(apply_err))
            outcome(applied.outcomes[1] :: types.Outcome, "created")

            local foreign = upload(owner, "foreign-photo.png", "image/png", PNG)
            local refused_asset, owner_err = executor:call(tool_id, {upload_id = foreign})
            test.is_nil(refused_asset)
            test.eq(assert(owner_err):kind(), errors.PERMISSION_DENIED)
            test.eq(assert(owner_err):details().code, "asset_adoption_denied")
        end)
    end)
end

return { run = test.run_cases(define) }
