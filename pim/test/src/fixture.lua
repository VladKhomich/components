-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Creates catalogs under a persisted harness actor and runs PIM operations as it.
local security = require("security")
local funcs = require("funcs")
local uuid = require("uuid")
local actors = require("actors")
local member_scope = require("member_scope")
local jobs = require("jobs")
local job_wait = require("job_wait")
local time = require("time")
local process = require("process")
local channel = require("channel")
local faults = require("faults")

local json = require("json")
local types = require("types")
local M = {}

M.DECLARATION = {
    dimensions = {
        { name = "channel", members = { "web", "marketplace" } },
        { name = "locale", members = { "en", "de", "de-AT" }, fallback = { ["de-AT"] = { "de" } } },
    },
    vocabularies = { { code = "colors" }, { code = "materials" }, { code = "categories", hierarchical = true } },
    aspects = {
        { namespace = "core", attributes = {
            { code = "name", type = "kickside.pim.types:text", scope = { "locale" }, index = "text",
              index_contexts = { { locale = "en" }, { locale = "de" } } },
            { code = "category", type = "kickside.pim.types:select", vocabulary = "categories", index = "key" },
            { code = "color", type = "kickside.pim.types:select", vocabulary = "colors", index = "key" },
            { code = "size", type = "kickside.pim.types:integer", index = "number" },
            { code = "gtin", type = "kickside.pim.types:identifier", unique = true, index = "key" },
            { code = "materials", type = "kickside.pim.types:select", vocabulary = "materials", cardinality = "set", index = "key" },
            { code = "care", type = "kickside.pim.types:text", default = "Clean with a damp cloth." },
            { code = "related", type = "kickside.pim.types:reference", cardinality = "set" },
        } },
        { namespace = "marketing", attributes = {
            { code = "description", type = "kickside.pim.types:rich_text", scope = { "locale" }, index = "text",
              index_contexts = { { locale = "en" } } },
            { code = "tagline", type = "kickside.pim.types:text", scope = { "channel", "locale" } },
        } },
        { namespace = "logistics", attributes = {
            { code = "net_weight", type = "kickside.pim.types:number", index = "number", config = { scale = 3 } },
        } },
        { namespace = "pricing", write = { sources = { "pricing" } }, attributes = {
            { code = "retail", type = "kickside.pim.types:number", index = "number", config = { scale = 2 } },
        } },
    },
    families = {
        { code = "footwear", aspects = { "core", "marketing", "logistics", "pricing" },
          variation = {
              { axes = { "core.color" }, own = { "core.materials" } },
              { axes = { "core.size" }, own = { "core.gtin", "logistics.net_weight" } },
          },
          requirements = {
              { id = "web", context = { locale = "all" }, require = { "core.name", "core.gtin" } },
              { id = "marketplace_de", context = { locale = "de" }, require = { "core.gtin", "logistics.net_weight" },
                authored = { "marketing.description" } },
          } },
    },
    channels = {
        { id = "web", requirements = { "web" } },
        { id = "marketplace", requirements = { "marketplace_de" } },
    },
    sources = {
        { id = "pricing", ordering = "sequence", writes = { "pricing" } },
        { id = "erp", ordering = "none", writes = { "core", "logistics" } },
    },
}

-- catalog(opts?) creates a catalog through the contract's create method as a
-- fresh actor; returns a handle whose call(op, request) runs as that actor.
type Call = (string, unknown) -> (unknown, error?)
-- executor is the funcs executor bound to the catalog's actor, for direct calls.
type Handle = { id: string, actor: security.Actor, executor: unknown, call: Call, async: Call }
M.Handle = Handle

-- seed_terms applies the reference vocabulary terms to a catalog.
function M.seed_terms(handle: Handle)
    local terms = {}
    for _, c in ipairs({ "moss", "slate", "clay", "sand" }) do terms[#terms + 1] = { term = { vocabulary = "colors", code = c }, labels = { en = c } } end
    for _, m in ipairs({ "nylon", "rubber", "leather" }) do terms[#terms + 1] = { term = { vocabulary = "materials", code = m }, labels = { en = m } } end
    terms[#terms + 1] = { term = { vocabulary = "categories", code = "footwear" }, labels = { en = "Footwear" } }
    terms[#terms + 1] = { term = { vocabulary = "categories", code = "hiking" }, parent = "footwear", labels = { en = "Hiking boots" } }
    local t, terr = handle.call("apply", { items = terms })
    assert(not terr, tostring(terr) .. " " .. require("json").encode(terr and terr:details() or {}))
    assert(t.applied == true, "terms applied")
end

local function member_executor(actor: security.Actor): funcs.Executor
    local scope = assert(member_scope.resolve(actor))
    return funcs.new():with_actor(actor):with_scope(scope:with(assert(security.policy("app:caller_only"))))
end

function M.catalog(opts: { bare: boolean?, tools: boolean? }?): Handle
    local actor = actors.member(uuid.v4(), opts and opts.tools)
    local executor = member_executor(actor)
    local bare = opts and opts.bare == true
    local created, cerr = executor:call("app:pim_call", { op = "create",
        request = { idempotency_key = "fixture", title = "Fixture catalog", declaration = (not bare) and M.DECLARATION or nil } })
    assert(not cerr, tostring(cerr))
    local catalog_id: string = created.catalog_id
    local handle: Handle = {
        id = catalog_id, actor = actor, executor = executor,
        call = function(op: string, request: unknown): (unknown, error?)
            return executor:call("app:pim_call", { op = op, catalog_id = catalog_id, request = request })
        end,
        async = function(op: string, request: unknown): (unknown, error?)
            return executor:async("app:pim_call", { op = op, catalog_id = catalog_id, request = request })
        end,
    }
    if not bare then
        assert(created.generation == 1, "schema generation")
        M.seed_terms(handle)
    end
    return handle
end

-- user(h) returns a call function that runs operations on h's catalog as a new
-- actor, and that actor's id.
function M.user(h: Handle): (Call, string)
    local actor = actors.member(uuid.v4())
    local executor = member_executor(actor)
    local call = function(op: string, request: unknown): (unknown, error?)
        return executor:call("app:pim_call", { op = op, catalog_id = h.id, request = request })
    end
    return call, actor:id()
end

-- boot(h) creates one model with two colors and three sizes each.
function M.boot(h: Handle): unknown
    local items = {
        { product = { sku = "RDG" }, create = { family = "footwear" }, set = {
            { attr = "core.name", ctx = { locale = "en" }, value = "Ridgeline hiking boot" },
            { attr = "core.name", ctx = { locale = "de" }, value = "Ridgeline Wanderstiefel" },
            { attr = "core.category", value = "hiking" },
            { attr = "marketing.description", ctx = { locale = "en" }, value = "Built for the long way home." },
        } },
    }
    for _, color in ipairs({ "moss", "slate" }) do
        items[#items + 1] = { product = { sku = "RDG-" .. color }, create = { parent = { sku = "RDG" } },
            set = { { attr = "core.color", value = color }, { attr = "core.materials", value = { "rubber", "nylon" } } } }
        for _, size in ipairs({ 40, 41, 42 }) do
            items[#items + 1] = { product = { sku = "RDG-" .. color .. "-" .. size }, create = { parent = { sku = "RDG-" .. color } },
                set = { { attr = "core.size", value = size },
                        { attr = "core.gtin", value = "0400" .. color .. size },
                        { attr = "logistics.net_weight", value = string.format("0.%d", 700 + size) } } }
        end
    end
    local out, err = h.call("apply", { items = items })
    assert(not err, tostring(err) .. " " .. require("json").encode(err and err:details() or {}))
    return out
end

function M.watch_meta(h: Handle, count: integer, generation: integer, status: string, pending: integer?): () -> ()
    local topic = "component." .. h.id
    local key = table.concat({ h.id, h.actor:id(), count, generation, status, pending }, ":")
    local notices = assert(process.listen(topic))
    faults.arm(key, "meta_observed", nil, { pid = tostring(process.pid()), topic = topic })
    return function()
        local deadline = time.after("10s")
        local meta, err = h.call("component_meta", {})
        local matched = meta and tonumber(meta.product_count) == count
            and tonumber(meta.generation) == generation and meta.status == status
            and (pending == nil or tonumber(meta.pending_proposal_count) == pending)
        if not err and not matched then
            local observed = channel.select({ notices:case_receive(), deadline:case_receive() })
            matched = observed.channel == notices
        end
        process.unlisten(notices)
        faults.take(key, { meta_observed = true })
        assert(not err, tostring(err))
        assert(matched, "missing committed public metadata for " .. key)
    end
end

function M.watch_thread(h: Handle, subject: string, after_seq: integer): () -> integer
    local hub = "user." .. h.actor:id()
    local updates = assert(process.listen("kickside.thread." .. h.id))
    assert(process.registry.register(hub))
    return function()
        local deadline = time.after("10s")
        local from_seq, limit = after_seq + 1, 1000
        local seq, err
        repeat
            local page, read_err = h.call("events", { from_seq = from_seq, limit = limit })
            if read_err then err = read_err; break end
            for _, event in ipairs(page.events) do
                if event.subject == subject then
                    seq = math.tointeger(event.seq)
                    break
                end
            end
            if seq or page.source_gap then break end
            from_seq = page.next_seq
            if #page.events < limit then
                local notice = channel.select({ updates:case_receive(), deadline:case_receive() })
                if notice.channel ~= updates then break end
            end
        until false
        process.registry.unregister(hub)
        process.unlisten(updates)
        assert(not err, tostring(err))
        return assert(seq, "missing committed thread event for " .. subject)
    end
end

function M.hold_deferred_settings(key: string): () -> (() -> ())
    local topic = "deferred_settings:" .. key
    local ready = assert(process.listen(topic))
    faults.arm(key, "pause_deferred_settings", nil, { pid = tostring(process.pid()), topic = topic })
    return function()
        local selected = channel.select({ ready:case_receive(), time.after("10s"):case_receive() })
        process.unlisten(ready)
        assert(selected.channel == ready, "execution did not reach deferred settings")
        return function()
            assert(process.send(selected.value, topic, true))
        end
    end
end

-- events reads decoded event bodies through the catalog owner's thread contract.
function M.events(h: Handle): { types.RawEvent }
    local page, err = h.call("events", {})
    assert(not err and page, tostring(err))
    local events: { types.RawEvent } = page.events
    for _, event in ipairs(events) do
        if type(event.body) == "string" then
            local body, berr = json.decode(event.body :: string)
            assert(not berr, tostring(berr))
            event.body = body
        end
    end
    return events
end

function M.await_plugin_job(handle: Handle, timeout: integer, deleting_attachment: string?)
    local deadline = time.now():add(timeout * time.SECOND)
    local found = assert(jobs.list_owner_jobs({ kind = "component", id = handle.id },
        { job_type = "kickside.pim.jobs:plugins" }, 1))
    local job = job_wait.settled(assert(found[1], "catalog has no plugin job").id, timeout, true)
    assert(job.status == "pending", tostring(job.last_error or job.status))
    if deleting_attachment then
        local deletions = assert(jobs.list_owner_jobs({ kind = "component", id = deleting_attachment },
            { job_type = "kickside.component:delete_worker" }, 1))
        local remaining = (deadline:unix_nano() - time.now():unix_nano()) / time.SECOND
        local deletion = job_wait.settled(assert(deletions[1], "attachment has no deletion job").id, remaining)
        assert(deletion.status == "done", tostring(deletion.last_error or deletion.status))
    end
end

function M.plugins(handle: Handle): { [string]: types.PluginView }
    local schema, err = handle.call("get_schema", {})
    assert(not err, tostring(err))
    local out: { [string]: types.PluginView } = {}
    for _, plugin in ipairs((schema :: types.SchemaView).plugins) do out[plugin.plugin] = plugin end
    return out
end

function M.plugin_entry(handle: Handle, id: string): types.PluginEntry?
    local schema = assert(handle.call("get_schema", {})) :: types.SchemaView
    for _, entry in ipairs(schema.declaration.plugins or {}) do if entry.use == id then return entry end end
    return nil
end

return M
