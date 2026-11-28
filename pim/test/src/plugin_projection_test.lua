-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local scoped = require("scoped")
local test = require("test")
local faults = require("faults")
local funcs = require("funcs")
local fixture = require("fixture")
local job_wait = require("job_wait")
local trash_fixture = require("trash_fixture")
local sql = require("sql")
local component = require("component")
local types = require("types")
local identity = require("identity")
local json = require("json")
local process = require("process")
local lifecycle_trace = require("lifecycle_trace")

type Map = { [string]: unknown }
local PLUGIN = "app:folding_plugin"
local KIND = "app:product_fold"

local function attachment(h: fixture.Handle): Map?
    local found, err = component.list_system({ impl_ids = { "app:plugin_attachment" }, meta = { owner = h.id }, include = { meta = true, private_context = true }, limit = 2 })
    assert(not err, tostring(err))
    assert(#(found or {}) <= 1, "one attachment per catalog")
    return found and found[1] :: Map?
end

local function view(h: fixture.Handle): Map
    local out, err = h.call("get_schema", {})
    assert(not err, tostring(err))
    for _, plugin in ipairs((out :: types.SchemaView).plugins) do if plugin.plugin == PLUGIN then return plugin :: Map end end
    error("installed plugin appears in the schema")
end

local function wait_for(h: fixture.Handle, parked: boolean): Map
    fixture.await_plugin_job(h, 3)
    local plugin = view(h)
    assert(plugin.lifecycle.state == "ready", json.encode(plugin.lifecycle))
    local projection = assert(plugin.projections[KIND]) :: Map
    if not projection.parked then
        local caught, err = h.call("settle", { kind = KIND, projection_key = "kickside.pim.plugin:" .. PLUGIN, max_ticks = 2 })
        if parked then
            test.eq(assert(err):kind(), errors.CONFLICT)
        else
            assert(caught and caught.done, tostring(err))
        end
        projection = assert(view(h).projections[KIND]) :: Map
        if caught then test.is_true((projection.last_seq :: integer) >= caught.event_count) end
    end
    test.eq(projection.parked, parked, json.encode(projection))
    return projection
end

local function rows(h: fixture.Handle): { Map }
    local db = assert(sql.get("app:db"))
    assert(db:execute("CREATE TABLE IF NOT EXISTS pim_test_plugin_fold (catalog_id TEXT NOT NULL, seq BIGINT NOT NULL, event_type TEXT NOT NULL, actor_id TEXT NOT NULL, marker TEXT NOT NULL, deliveries BIGINT NOT NULL, PRIMARY KEY (catalog_id, seq))", {}))
    local out, err = db:query("SELECT seq, event_type, actor_id, marker, deliveries FROM pim_test_plugin_fold WHERE catalog_id = $1 ORDER BY seq", { h.id })
    db:release()
    assert(not err, tostring(err))
    return out :: { Map }
end

local function activate(h: fixture.Handle, enabled: boolean, fail: boolean?)
    local request: Map = enabled and { declaration = { plugins = { { use = PLUGIN } } }, plugin_configs = { [PLUGIN] = { fail = fail == true } } }
        or { declaration = { remove = { plugins = { PLUGIN } } } }
    local _, err = h.call("apply_schema", request)
    assert(not err, tostring(err))
end

local function define()
    test.describe("declared plugin projections", function()
        test.it("calls attached before registering and detached before deleting", function()
            local h = fixture.catalog()
            rows(h)
            lifecycle_trace.start(h.id)
            activate(h, true)
            wait_for(h, false)
            test.eq(table.concat(lifecycle_trace.read(h.id).calls, ","), "attached,register")

            local attached = assert(attachment(h))
            activate(h, false)
            fixture.await_plugin_job(h, 30, attached.component_id)
            test.eq(table.concat(lifecycle_trace.read(h.id).calls, ","), "attached,register,detached,delete")
            test.is_nil(attachment(h))
        end)

        test.it("preserves the attachment and skips registration on unchanged reconciliation", function()
            local h = fixture.catalog()
            activate(h, true)
            wait_for(h, false)
            local before = assert(attachment(h))
            local as_of = assert(h.call("get_schema", {})).as_of
            lifecycle_trace.start(h.id)
            assert(h.call("demand_plugin_job", {}))
            fixture.await_plugin_job(h, 10)
            local after = assert(attachment(h))
            test.eq(after.component_id, before.component_id)
            test.eq(json.encode(after.private_context), json.encode(before.private_context))
            test.eq(json.encode(after.meta), json.encode(before.meta))
            test.eq(assert(h.call("get_schema", {})).as_of, as_of)
            test.eq(#lifecycle_trace.read(h.id).calls, 0)
        end)

        test.it("resets the projection when only the activation start sequence changes", function()
            local h = fixture.catalog()
            activate(h, true)
            local before = wait_for(h, false)
            local attached = assert(attachment(h))
            lifecycle_trace.start(h.id)
            local reset = assert(h.call("configure_plugin", { plugin = PLUGIN, config = { fail = false }, reset = true }))
            test.not_nil(reset.seq)
            local after = wait_for(h, false)
            test.is_true(after.last_seq > before.last_seq)
            test.eq(assert(attachment(h)).component_id, attached.component_id)
            test.eq(table.concat(lifecycle_trace.read(h.id).calls, ","), "attached,reset")
        end)

        test.it("isolates a deterministic attach refusal from another plugin", function()
            local h = fixture.catalog()
            lifecycle_trace.start(h.id, errors.INVALID)
            assert(h.call("apply_schema", { declaration = { plugins = { { use = PLUGIN }, { use = "app:state_plugin" } } } }))
            fixture.await_plugin_job(h, 10)
            local lifecycle = assert(h.call("plugin_context", { plugin = PLUGIN })).lifecycle
            test.eq(lifecycle.state, "failed")
            test.eq(lifecycle.error.code, "plugin_attach_failed")
            test.eq(lifecycle.error.kind, errors.INVALID)
            test.eq(table.concat(lifecycle_trace.read(h.id).calls, ","), "attached")
            test.eq(assert(h.call("plugin_context", { plugin = "app:state_plugin" })).lifecycle.state, "ready")
            test.eq(assert(h.call("apply", { items = { { product = { sku = "ISOLATED" }, create = {} } } })).outcomes[1].outcome, "created")
        end)

        test.it("retries a transient attach refusal before registering the projection", function()
            local h = fixture.catalog()
            lifecycle_trace.start(h.id, errors.UNAVAILABLE)
            activate(h, true)
            fixture.await_plugin_job(h, 30)
            local state = assert(h.call("plugin_context", { plugin = PLUGIN }))
            test.eq(state.lifecycle.state, "ready")
            test.not_nil(state.projections[KIND])
            test.eq(table.concat(lifecycle_trace.read(h.id).calls, ","), "attached,attached,register")
        end)

        test.it("refuses to reuse an attachment squatted by another actor", function()
            local h = fixture.catalog()
            activate(h, true)
            wait_for(h, false)
            local id = assert(attachment(h)).component_id
            rows(h)
            local deleted = assert((h.executor :: funcs.Executor):call("app:pim_call", {
                op = "delete_component", catalog_id = id,
            }))
            test.is_true(deleted.success, tostring(deleted.error))
            test.eq(job_wait.settled(assert(deleted.job_id), 30).status, "done")

            local other = scoped.member()
            local replacement = assert(other.call("register_component", { component_id = id, impl_id = "app:plugin_attachment",
                private_context = { catalog_id = h.id, pim_plugin = PLUGIN }, meta = { title = "Replacement" } }))
            test.is_true(replacement.success, tostring(replacement.error))
            assert(h.call("configure_plugin", { plugin = PLUGIN, config = { fail = false }, reset = true }))
            fixture.await_plugin_job(h, 10)
            local lifecycle = assert(h.call("plugin_context", { plugin = PLUGIN })).lifecycle
            test.eq(lifecycle.state, "failed")
            test.eq(lifecycle.error.kind, errors.CONFLICT)
            test.eq(lifecycle.error.code, "attachment_mismatch")
            local meta = assert(other.call("component_meta", {}, id))
            test.eq(meta.title, "Replacement")
        end)

        test.it("keeps the state feed working after saving unchanged configuration",function()
            local h=fixture.catalog()
            assert(h.call("apply_schema",{declaration={plugins={{use="app:state_plugin"}}},plugin_configs={["app:state_plugin"]={marker="stable"}}}))
            fixture.await_plugin_job(h, 3)
            test.eq(assert(h.call("plugin_context", { plugin = "app:state_plugin" })).lifecycle.state, "ready")
            local before=assert(h.call("get_schema",{})).as_of
            assert(h.call("configure_plugin",{plugin="app:state_plugin",config={marker="stable"}}))
            test.eq(assert(h.call("get_schema",{})).as_of,before)
            local page,err=h.call("plugin_feed",{plugin="app:state_plugin",kind="app:state_fold"})
            test.is_nil(err,tostring(err))
            test.not_nil(page)
        end)
        test.it("bootstraps every existing record on idle member activation and follows changes and deletes", function()
            local member = scoped.member()
            local h = scoped.catalog(member)
            assert(h.call("apply", { items = { { product = { sku = "STATE-1" }, create = { family = "footwear" } }, { product = { sku = "STATE-2" }, create = { family = "footwear" } } } }))
            local activated, err = h.call("apply_schema", { declaration = { plugins = { { use = "app:state_plugin" } } }, plugin_configs = { ["app:state_plugin"] = { marker = "state" } } })
            test.is_nil(err, tostring(err))
            fixture.await_plugin_job(h, 3)
            local current = assert(h.call("plugin_context", { plugin = "app:state_plugin" })) :: Map
            test.eq(current.lifecycle.state, "ready", json.encode(current.lifecycle))
            local projection = { kind = "app:state_fold", projection_key = "kickside.pim.plugin:app:state_plugin" }
            local function recorded(): Map?
                local db = assert(sql.get("app:db"))
                assert(db:execute("CREATE TABLE IF NOT EXISTS pim_test_plugin_state (catalog_id TEXT NOT NULL, product_id TEXT NOT NULL, body TEXT NOT NULL, PRIMARY KEY (catalog_id, product_id))", {}))
                local rows = assert(db:query("SELECT body FROM pim_test_plugin_state WHERE catalog_id=$1", { h.id }))
                db:release()
                if #rows ~= 2 then return nil end
                for _, row in ipairs(rows) do
                    local item = json.decode(row.body) :: Map
                    if item.change.sku == "STATE-1" then return item end
                end
                return nil
            end
            test.is_true(assert(h.call("settle", projection)).done)
            local first = assert(recorded(), "state bootstrap delivers the existing product")
            test.is_true(first.bootstrap)
            test.eq(first.change.op, "upsert")
            test.eq(first.change.sku, "STATE-1")
            test.eq(first.config.marker, "state")
            test.eq(first.plugin, "app:state_plugin")
            test.not_nil(first.attachment_id)
            assert(h.call("apply", { items = { { product = { sku = "STATE-1" }, expect_version = "any", set = { { attr = "core.care", value = "changed" } } } } }))
            test.is_true(assert(h.call("settle", projection)).done)
            test.eq(recorded().change.values["core.care"][""], "changed")
            assert(h.call("apply", { items = { { product = { sku = "STATE-1" }, expect_version = "any", delete = true } } }))
            test.is_true(assert(h.call("settle", projection)).done)
            test.eq(recorded().change.op, "delete")
            local out, denied = funcs.new():with_actor(member.actor):with_scope(member.scope:with(assert(require("security").policy("app:caller_only")))):call("app:direct_call", { id="app:plugin_state_worker", input={} })
            test.is_nil(out)
            test.eq(denied:kind(), errors.PERMISSION_DENIED)
            assert(h.call("configure_plugin", { plugin="app:state_plugin", config={fail=true} }))
            fixture.await_plugin_job(h, 3)
            local _, blocked = h.call("settle", projection)
            test.eq(assert(blocked):kind(), errors.CONFLICT)
            local parked = assert(h.call("plugin_context", { plugin = "app:state_plugin" })).projections["app:state_fold"]
            test.is_true(parked.parked)
            test.not_nil(parked.error)

        end)

        test.it("refuses a registration from another captured plugin configuration", function()
            local h = fixture.catalog()
            local plugin, kind = "app:state_plugin", "app:state_fold"
            local topic = "projection_registered:" .. h.id
            local registered = assert(process.listen(topic))
            faults.arm(h.id, "projection_registered", nil, { pid = tostring(process.pid()), topic = topic })
            assert(h.call("apply_schema", { declaration = { plugins = { { use = plugin } } },
                plugin_configs = { [plugin] = { marker = "captured" } } }))
            local signal, open = registered:receive()
            process.unlisten(registered)
            assert(open and signal, "fixture observes the committed registration")
            local caught = assert(h.call("settle", { kind = kind, projection_key = "kickside.pim.plugin:" .. plugin }))
            test.is_true(caught.done)

            local request = { plugin = plugin, kind = kind }
            local executor = (h.executor :: funcs.Executor):with_context({ pim_test_mismatched_registration = h.id })
            local competing, competing_err = h.call("plugin_feed", request)
            local out, err = executor:call("app:pim_call", { op = "plugin_feed", catalog_id = h.id, request = request })
            test.is_nil(out)
            test.eq(err:kind(), errors.UNAVAILABLE)
            test.eq(err:details().code, "plugin_registration_pending")
            test.is_true(err:retryable())
            test.is_nil(competing_err, tostring(competing_err))
            test.eq(competing.config.marker, "captured")
        end)
        test.it("bounds feed pages, keeps bootstrap in its token and admits only active declared projections", function()
            local h=fixture.catalog()
            local items: { Map } = {}
            for i=1,201 do items[#items+1]={product={sku="PAGE-"..i},create={family="footwear"}} end
            assert(h.call("apply",{items=items}))
            local _,inactive=h.call("plugin_feed",{plugin="app:state_plugin",kind="app:state_fold"})
            test.eq(inactive:kind(),errors.NOT_FOUND)
            test.eq(inactive:details().code,"plugin_inactive")
            assert(h.call("apply_schema",{declaration={plugins={{use="app:state_plugin"}}},plugin_configs={["app:state_plugin"]={marker="page"}}}))
            fixture.await_plugin_job(h, 3)
            test.eq(assert(h.call("plugin_context", { plugin = "app:state_plugin" })).lifecycle.state, "ready")
            local first=assert(h.call("plugin_feed",{plugin="app:state_plugin",kind="app:state_fold"}))
            test.eq(#first.changes,200)
            test.is_true(first.bootstrap)
            test.is_false(first.done)
            test.eq(first.config.marker,"page")
            local second=assert(h.call("plugin_feed",{plugin="app:state_plugin",kind="app:state_fold",token=first.token}))
            test.eq(#second.changes,1)
            test.is_true(second.bootstrap)
            test.is_true(second.done)
            local host_position=assert(h.call("get_schema",{})).as_of
            faults.arm(h.id, "feed_head", nil, { event_count = host_position + 1 })
            local behind=assert(h.call("plugin_feed",{plugin="app:state_plugin",kind="app:state_fold",token=first.token}))
            test.eq(#behind.changes,1)
            test.is_false(behind.done)
            local caught_up=assert(h.call("plugin_feed",{plugin="app:state_plugin",kind="app:state_fold",token=first.token}))
            test.is_true(caught_up.done)

            local third=assert(h.call("plugin_feed",{plugin="app:state_plugin",kind="app:state_fold",token=second.token}))
            test.eq(#third.changes,0)
            test.is_false(third.bootstrap)
            test.is_true(third.done)
            -- The position alone carries no observation of the tombstone floor.
            local saved=assert(json.decode(second.token))
            saved.cursor.expiry_floor=nil
            local saved_token=assert(json.encode(saved))
            local function resume_saved(): Map
                return assert(h.call("plugin_feed",{plugin="app:state_plugin",kind="app:state_fold",token=saved_token}))
            end
            local current=resume_saved()
            test.is_nil(current.gap)
            test.eq(#current.changes,0)
            test.eq(current.token,third.token)
            local _,bad=h.call("plugin_feed",{plugin="app:state_plugin",kind="app:state_fold",token="malformed"})
            test.eq(bad:kind(),errors.INVALID)
            local _,undeclared=h.call("plugin_feed",{plugin="app:state_plugin",kind="app:other"})
            test.eq(undeclared:details().code,"plugin_projection_invalid")
            local reader=fixture.user(h)
            local _,denied=reader("plugin_feed",{plugin="app:state_plugin",kind="app:state_fold"})
            test.eq(denied:kind(),errors.PERMISSION_DENIED)
            local other=fixture.catalog()
            assert(other.call("apply_schema",{declaration={plugins={{use="app:state_plugin"}}},plugin_configs={["app:state_plugin"]={}}}))
            fixture.await_plugin_job(other, 3)
            test.eq(assert(other.call("plugin_context", { plugin = "app:state_plugin" })).lifecycle.state, "ready")
            local _,foreign=other.call("plugin_feed",{plugin="app:state_plugin",kind="app:state_fold",token=second.token})
            test.eq(foreign:kind(),errors.INVALID)
            assert(h.call("apply",{items={{product={sku="PAGE-1"},expect_version="any",set={{attr="core.care",value="after gap"}}}}}))
            local position=assert(h.call("get_schema",{})).as_of
            local db=assert(sql.get("app:db"))
            assert(db:execute("UPDATE kickside_pim_catalog SET tombstone_floor_seq=$1 WHERE catalog_id=$2",{position,h.id}))
            db:release()
            local reset=assert(h.call("plugin_feed",{plugin="app:state_plugin",kind="app:state_fold",token=second.token}))
            test.is_true(reset.bootstrap)
            test.eq(#reset.changes,200)
            test.is_false(reset.done)
            local replaced=resume_saved()
            test.eq(assert(replaced.gap).floor,position)
            test.is_true(replaced.bootstrap)
            test.eq(replaced.token,reset.token)
            local resumed=assert(h.call("plugin_feed",{plugin="app:state_plugin",kind="app:state_fold",token=replaced.token}))
            test.is_nil(resumed.gap)
            test.is_true(resumed.done)
        end)

        test.it("resets a replica when a tombstone expires during bootstrap", function()
            local h = fixture.catalog()
            assert(h.call("apply_schema", { declaration = { policy = { trash_days = 1, tombstone_days = 1 } } }))
            local sku = "EXPIRED-DURING-BOOTSTRAP"
            local created = assert(h.call("apply", { items = { { product = { sku = sku }, create = { family = "footwear" } } } }))
            local expired = assert(created.outcomes[1].product_id)
            local items: { types.ApplyItem } = {}
            for i = 1, 201 do
                items[i] = { product = { sku = "REPLICA-" .. i }, create = { family = "footwear" } }
            end
            test.is_true(assert(h.call("apply", { items = items })).applied)
            assert(h.call("apply_schema", { declaration = { plugins = { { use = "app:state_plugin" } } } }))
            fixture.await_plugin_job(h, 3)
            test.eq(assert(h.call("plugin_context", { plugin = "app:state_plugin" })).lifecycle.state, "ready")

            local replica: { [string]: boolean } = {}
            local token: string? = nil
            local function pull(): Map
                return assert(h.call("plugin_feed", { plugin = "app:state_plugin", kind = "app:state_fold", token = token }))
            end
            local function commit(page: Map)
                if page.gap then replica = {} end
                for _, change in ipairs(page.changes) do
                    replica[change.product_id] = change.op == "upsert" and true or nil
                end
                token = page.token
            end

            local first = pull()
            test.is_true(first.bootstrap)
            test.is_false(first.done)
            test.is_nil(first.gap)
            commit(first)
            test.is_true(replica[expired])
            local ordinary = pull()
            test.is_true(ordinary.bootstrap)
            test.is_true(ordinary.done)
            test.is_nil(ordinary.gap)

            test.eq(trash_fixture.trash(h, sku), expired)
            for _ = 1, 2 do
                trash_fixture.exec("UPDATE kickside_pim_product SET state_at=$1 WHERE catalog_id=$2 AND product_id=$3",
                    { "2000-01-01T00:00:00Z", h.id, expired })
                trash_fixture.run_owner(h)
            end
            test.is_nil(trash_fixture.product(h, expired))
            local last = first.changes[#first.changes]
            local public = assert(h.call("list_changes", { cursor = { seq = last.updated_seq, product_id = last.product_id } }))
            local floor = assert(public.gap).floor

            local replacement = pull()
            test.is_true(replacement.bootstrap)
            test.is_false(replacement.done)
            test.eq(#replacement.changes, 200)
            local retry = pull()
            commit(replacement)
            test.is_nil(replica[expired], "the replica drops the expired product when it commits the reset")
            test.eq(assert(replacement.gap).floor, floor)
            test.eq(assert(retry.gap).floor, floor, "an uncommitted replacement still signals the gap")

            local continuation = pull()
            test.is_nil(continuation.gap)
            test.is_true(continuation.bootstrap)
            test.is_true(continuation.done)
            test.eq(#continuation.changes, 1)
            commit(continuation)
            local count = 0
            for _ in pairs(replica) do count = count + 1 end
            test.eq(count, #items)
        end)

        test.it("answers the same projection progress in schema options and plugin context", function()
            local h = fixture.catalog()
            activate(h, true)
            local progress = wait_for(h, false)
            local context = assert(h.call("plugin_context", { plugin = PLUGIN })) :: Map
            local options = assert(h.call("schema_options", {})) :: types.SchemaOptions
            local option: types.PluginOption? = nil
            for _, entry in ipairs(options.plugins) do if entry.plugin == PLUGIN then option = entry end end
            test.not_nil(option)
            test.is_true(option.active)
            test.not_nil(option.config_schema)
            local listed = option.projections["app:product_fold"]
            test.not_nil(listed)
            test.is_nil(listed.cursor_id)
            test.is_nil(context.projections["app:product_fold"].cursor_id)
            test.eq(listed.last_seq, progress.last_seq)
            test.eq(listed.last_seq, context.projections["app:product_fold"].last_seq)
            test.eq(listed.parked, context.projections["app:product_fold"].parked)
            test.eq(listed.bootstrapping, context.projections["app:product_fold"].bootstrapping)
        end)

        test.it("separates attachment identity by plugin and activation generation", function()
            local one = assert(identity.attachment_id("catalog", "app:one", 1))
            test.eq(assert(identity.attachment_id("catalog", "app:one", 1)), one)
            test.is_true(assert(identity.attachment_id("catalog", "app:two", 1)) ~= one)
            test.is_true(assert(identity.attachment_id("catalog", "app:one", 2)) ~= one)
        end)
        test.it("refuses lifecycle provisioning by a catalog reader", function()
            local h = fixture.catalog()
            local reader, id = fixture.user(h)
            local _, gerr = h.call("grant", { subject_id = id, mask = 1 })
            test.is_nil(gerr, tostring(gerr))
            local _, err = reader("configure_plugin", { plugin = PLUGIN, config = {} })
            test.not_nil(err)
            test.eq((err :: error):kind(), errors.PERMISSION_DENIED)
        end)

        test.it("starts at activation, follows new facts, removes on deactivation and uses a new attachment on reactivation", function()
            local h = fixture.catalog()
            assert(h.call("apply", { items = { { product = { sku = "PLUGIN-1" }, create = { family = "footwear" } } } }))
            activate(h, true)
            wait_for(h, false)
            local attached = assert(attachment(h))
            test.eq((attached.private_context :: Map).catalog_id, h.id)
            test.eq((attached.meta :: Map).owner, h.id)
            test.is_nil(attached.parent_id)
            local created_db=assert(sql.get("app:db"))
            local receipt=assert(created_db:query("SELECT token FROM kickside_pim_creation WHERE catalog_id=$1 AND component_id=$2 AND reserved_at IS NULL",{h.id,attached.component_id}))[1]
            assert(created_db:release())
            test.eq(receipt.token,(attached.private_context :: Map).pim_creation)
            test.eq(#rows(h), 0)
            assert(h.call("apply", { items = { { product = { sku = "PLUGIN-1" }, expect_version = "any", set = { { attr = "core.care", value = "Dry clean" } } } } }))
            wait_for(h, false)
            test.eq(#rows(h), 1)
            test.eq(rows(h)[1].event_type, "kickside.pim.events:product.changed")
            test.eq(rows(h)[1].actor_id, h.actor:id())
            activate(h, false)
            fixture.await_plugin_job(h, 30, attached.component_id)
            test.is_nil(attachment(h))
            local db=assert(sql.get("app:db"))
            local provenance=assert(db:query("SELECT component_id FROM kickside_pim_creation WHERE catalog_id=$1 AND component_id=$2",{h.id,attached.component_id}))
            assert(db:release())
            test.eq(#provenance,0,"intentional attachment removal releases its creation record")
            test.is_false(view(h).active)
            local historical = h.call("get_schema", { generation = 2 }) :: types.SchemaView
            local was_active = false
            for _, p in ipairs(historical.plugins) do if p.plugin == PLUGIN then was_active = p.active end end
            test.is_true(was_active)
            local listing = h.call("plugin_projections", {}) :: { projections: { Map } }
            for _, p in ipairs(listing.projections) do test.is_false(p.kind == "app:product_fold") end
            assert(h.call("apply", { items = { { product = { sku = "PLUGIN-2" }, create = { family = "footwear" } } } }))
            activate(h, true)
            wait_for(h, false)
            test.eq(#rows(h), 0)
            test.is_true(assert(attachment(h)).component_id ~= attached.component_id)
        end)

        test.it("reuses the confirmed activation receipt for a new physical attachment", function()
            local function registration(id: unknown): Map
                local db = assert(sql.get("app:db"))
                local stored, err = db:query([[SELECT c.secrets_incarnation,r.catalog_id,r.component_id,r.request,r.token,r.reserved_at
                    FROM kickside_pim_creation r JOIN kickside_components c ON CAST(c.component_id AS TEXT)=r.component_id
                    WHERE c.component_id=$1]], {id})
                assert(db:release())
                assert(stored, tostring(err))
                return assert(stored[1]) :: Map
            end
            local h = fixture.catalog()
            activate(h, true)
            wait_for(h, false)
            local before = assert(attachment(h))
            local initial = registration(before.component_id)
            test.is_true(type(initial.secrets_incarnation) == "string" and initial.secrets_incarnation ~= "")
            test.is_nil(initial.reserved_at)
            rows(h) -- initialize the plugin's fold table used by its deletion hook
            local deleted = assert((h.executor :: funcs.Executor):call("app:pim_call", {
                op="delete_component",catalog_id=before.component_id,request={}
            }))
            test.is_true(deleted.success)
            test.eq(job_wait.settled(assert(deleted.job_id), 30).status, "done")
            test.is_nil(attachment(h))
            lifecycle_trace.start(h.id)
            local reset = assert(h.call("configure_plugin", { plugin = PLUGIN, config = { fail = false }, reset = true }))
            test.not_nil(reset.seq)
            wait_for(h, false)
            local after = assert(attachment(h))
            local replacement = registration(after.component_id)
            test.is_true(type(replacement.secrets_incarnation) == "string" and replacement.secrets_incarnation ~= "")
            test.is_true(initial.secrets_incarnation ~= replacement.secrets_incarnation)
            for _, key in ipairs({"catalog_id", "component_id", "request", "token", "reserved_at"}) do
                test.is_true(initial[key] == replacement[key], "PIM creation receipt changed at " .. key)
            end
            test.eq(after.component_id, before.component_id)
            test.eq(table.concat(lifecycle_trace.read(h.id).calls, ","), "attached,reset")
            test.eq((after.private_context :: Map).pim_creation, (before.private_context :: Map).pim_creation)
            test.eq((after.meta :: Map).owner, h.id)
            test.is_nil(after.parent_id)
        end)

        test.it("removes plugin projections beyond the first discovery page", function()
            local h=fixture.catalog()
            assert(h.call("projection_padding",{}))
            activate(h,true)
            wait_for(h,false)
            local attached = assert(attachment(h))
            activate(h,false)
            fixture.await_plugin_job(h, 30, attached.component_id)
            test.is_nil(attachment(h))
            local page=assert(h.call("plugin_projections",{}))
            for _,projection in ipairs(page.projections) do
                test.is_true(projection.projection_key~="kickside.pim.plugin:"..PLUGIN)
            end
        end)

        test.it("resets changed configuration at its fact without replaying prior events", function()
            local h = fixture.catalog()
            activate(h, true)
            wait_for(h, false)
            assert(h.call("apply", { items = { { product = { sku = "CONFIG-1" }, create = { family = "footwear" } } } }))
            wait_for(h, false)
            test.eq(rows(h)[1].marker, "initial")
            assert(h.call("configure_plugin", { plugin = PLUGIN, config = { fail = false, marker = "reconfigured" } }))
            wait_for(h, false)
            assert(h.call("apply", { items = { { product = { sku = "CONFIG-2" }, create = { family = "footwear" } } } }))
            wait_for(h, false)
            local recorded = rows(h)
            test.eq(#recorded, 2)
            test.eq(recorded[1].marker, "initial")
            test.eq(recorded[2].marker, "reconfigured")
            test.eq(tonumber(recorded[1].deliveries), 1)
        end)

        test.it("keeps the cursor and recordings on unrelated and repeated schema changes", function()
            local h = fixture.catalog()
            assert(h.call("apply", { items = { { product = { sku = "STABLE-1" }, create = { family = "footwear" } } } }))
            activate(h, true)
            local before = wait_for(h, false)
            local recorded = rows(h)
            assert(h.call("apply_schema", { declaration = { policy = { trash_days = 31 } } }))
            local after = wait_for(h, false)
            test.is_true((after.last_seq :: integer) >= (before.last_seq :: integer))
            -- Core acknowledges the new schema event without delivering it to this worker.
            assert(h.call("apply_schema", { declaration = { policy = { trash_days = 31 } } }))
            test.eq(wait_for(h, false).last_seq, after.last_seq)
            local after_rows = rows(h)
            test.eq(#after_rows, #recorded)
            for i, row in ipairs(after_rows) do
                for key, value in pairs(recorded[i]) do test.eq(row[key], value) end
            end
        end)

        test.it("parks a failing plugin cursor while catalog commands continue", function()
            local h = fixture.catalog()
            activate(h, true, true)
            local _, err = h.call("apply", { items = { { product = { sku = "FAIL-1" }, create = { family = "footwear" } } } })
            test.is_nil(err, tostring(err))
            local state = wait_for(h, true)
            test.not_nil(state.error)
            local out, next_err = h.call("apply", { items = { { product = { sku = "FAIL-2" }, create = { family = "footwear" } } } })
            test.is_nil(next_err, tostring(next_err))
            test.is_true((out :: types.ApplyResult).applied)
            test.is_true((view(h).projections["app:product_fold"] :: Map).parked == true)
        end)

        for _, declaration in ipairs({
            { plugin = "app:missing_worker_plugin", kind = "app:missing_fold", error_kind = errors.NOT_FOUND,
                message = "entry not found: app:absent_worker" },
            { plugin = "app:wrong_worker_plugin", kind = "app:wrong_fold", error_kind = errors.INVALID,
                message = "worker_ref target is not a declared projection worker: app:pim_call" },
            { plugin = "app:scoped_worker_plugin", kind = "app:scoped_fold", error_kind = errors.PERMISSION_DENIED,
                message = "private or scoped projection worker is not allowed: app:scoped_plugin_worker" },
        }) do
            test.it("records the Threads registration refusal for " .. declaration.plugin, function()
                local h = fixture.catalog()
                local applied, apply_err = h.call("apply_schema", { declaration = { plugins = { { use = declaration.plugin } } } })
                test.is_nil(apply_err, tostring(apply_err))
                test.eq(applied.generation, 2)

                fixture.await_plugin_job(h, 3)
                local lifecycle = assert(h.call("plugin_context", { plugin = declaration.plugin })).lifecycle
                test.eq(lifecycle.state, "failed")
                test.eq(lifecycle.error.kind, declaration.error_kind)
                test.is_nil(lifecycle.error.code)
                test.eq(lifecycle.error.message, declaration.message)
                local listed = assert(h.call("plugin_projections", {}))
                for _, projection in ipairs(listed.projections) do
                    test.is_false(projection.kind == declaration.kind)
                end
            end)
        end
    end)
end
return { run = test.run_cases(define) }
