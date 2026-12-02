-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Creates boards under a persisted harness actor and runs work operations as it.
local security = require("security")
local funcs = require("funcs")
local uuid = require("uuid")
local json = require("json")
local registry = require("registry")
local actors = require("actors")
local sql = require("sql")
local M = {}

function M.bare_profile(): boolean
    local bare, err = registry.get("app:bare_work_test")
    if bare then return true end
    assert(errors.is(err, errors.NOT_FOUND), tostring(err))
    return false
end

M.DECLARATION = {
    key_prefix = "ENG",
    fields = {
        { code = "title", form = "text", track = true },
        { code = "estimate", form = "int", index = "number", track = true },
        { code = "assignee", type = "principal", index = "key", track = true },
        { code = "labels", form = "text", cardinality = "set" },
        { code = "priority", type = "option", options = { { id = "p0", label = "Urgent", order = 1 }, { id = "p4", label = "None", order = 9 } },
          index = "number", track = true },
        { code = "number", type = "counter" },
    },
    item_types = {
        { id = "epic", title = "Epic", process = "delivery", parent_types = {}, fields = { "title", "assignee", "priority", "number" } },
        { id = "story", title = "Story", process = "delivery", parent_types = { false, "epic" },
          fields = { "title", "assignee", "priority", "estimate", "labels", "number" }, inherit = { "priority" } },
        { id = "task", title = "Task", process = "delivery", parent_types = { false, "story", "task" }, fields = { "title", "estimate", "labels" } },
    },
    relation_types = {
        { id = "blocks", outward = "blocks", inward = "blocked by" },
        { id = "relates", outward = "relates to", inward = "relates to", symmetric = true },
        { id = "duplicates", outward = "duplicates", inward = "duplicated by", cardinality = "one" },
    },
    processes = {
        { id = "delivery", initial = "open", states = { { id = "open", name = "Open", category = "started" } } },
    },
}

local function copy(value: unknown): { [string]: unknown }
    return assert(json.decode(assert(json.encode(value)))) :: { [string]: unknown }
end

local function chain(id: string, length: integer): { [string]: unknown }
    local states, transitions = {}, {}
    for i = 0, length do states[#states + 1] = { id = "s" .. i, category = i == length and "completed" or "unstarted" } end
    for i = 0, length - 1 do
        transitions[#transitions + 1] = { id = "step" .. i, from = { "s" .. i }, to = "s" .. (i + 1), auto = true, default = true }
    end
    return { id = id, initial = "s0", states = states, transitions = transitions }
end

-- WORKFLOW_PROCESS is a human process with transitions, effects and entry requirements.
M.WORKFLOW_PROCESS = {
    id = "delivery", name = "Delivery", initial = "todo",
    states = {
        { id = "todo", name = "To do", category = "unstarted" },
        { id = "doing", name = "Doing", category = "started" },
        { id = "review", name = "Review", category = "started", require = { "estimate" } },
        { id = "done", name = "Done", category = "completed" },
        { id = "canceled", name = "Canceled", category = "canceled" },
    },
    transitions = {
        { id = "start", name = "Start", from = { "todo" }, to = "doing", require = { "assignee" },
          set = { { field = "started", value = "$now" }, { field = "closer", clear = true } } },
        { id = "to_review", name = "Review", from = { "doing" }, to = "review" },
        { id = "finish", name = "Finish", from = { "doing", "review" }, to = "done",
          set = { { field = "finished", value = "$now" }, { field = "closer", value = "$actor" }, { field = "snapshot", copy = "title" },
                  { field = "note", value = "shipped" } } },
        { id = "reopen", name = "Reopen", from = { "done", "canceled" }, to = "todo", set = { { field = "finished", clear = true } } },
        { id = "cancel", name = "Cancel", from = "any", to = "canceled" },
    },
}

-- workflow returns the reference declaration with the workflow process, the fields its effects write,
-- and two item types that run auto chains of 8 and 9 steps.
function M.workflow(prefix: string): { [string]: unknown }
    local d = M.declaration(prefix)
    local fields = d.fields :: { { [string]: unknown } }
    fields[#fields + 1] = { code = "started", form = "time" }
    fields[#fields + 1] = { code = "finished", form = "time", intervals = true }
    fields[#fields + 1] = { code = "closer", type = "principal" }
    fields[#fields + 1] = { code = "snapshot", form = "text" }
    fields[#fields + 1] = { code = "note", form = "text" }
    local item_types = d.item_types :: { { [string]: unknown } }
    for _, t in ipairs(item_types) do
        local carried = t.fields :: { string }
        for _, key in ipairs({ "started", "finished", "closer", "snapshot", "note" }) do carried[#carried + 1] = key end
        if t.id == "task" then carried[#carried + 1] = "assignee" end
    end
    item_types[1].process = "epic_flow"
    item_types[#item_types + 1] = { id = "short", process = "short_chain", parent_types = {}, fields = { "title" } }
    item_types[#item_types + 1] = { id = "long", process = "long_chain", parent_types = {}, fields = { "title" } }
    local delivery = copy(M.WORKFLOW_PROCESS)
    d.processes = { delivery, { id = "epic_flow", initial = "open", states = { { id = "open", category = "started" } } },
        chain("short_chain", 8), chain("long_chain", 9) }
    return d
end

-- regional_workflow returns a declaration whose parallel state runs qa and security regions from a shared review state.
function M.regional_workflow(): { [string]: unknown }
    return { key_prefix = M.fresh_prefix(), fields = { { code = "owner", type = "principal" } },
        item_types = { { id = "task", process = "flow", fields = { "owner" } } },
        processes = { { id = "flow", initial = "todo", states = {
            { id = "todo", category = "unstarted" },
            { id = "parallel", category = "started", kind = "parallel", join = "all", regions = {
                { id = "qa", initial = "review" }, { id = "security", initial = "review" },
            } },
            { id = "review", category = "started" }, { id = "done", category = "completed" },
            { id = "canceled", category = "canceled" },
        }, transitions = {
            { id = "start", from = { "todo" }, to = "parallel" },
            { id = "pass", from = { "review" }, to = "done" },
            { id = "cancel", from = { "review" }, to = "canceled" },
        } } } }
end

type Call = (string, unknown) -> (unknown, error?)
type Handle = { id: string, prefix: string, create_key: string?, actor: security.Actor, executor: unknown, call: Call }
M.Handle = Handle

local function handle_for(actor: security.Actor, board_id: string, prefix: string, executor: funcs.Executor): Handle
    return {
        id = board_id, prefix = prefix, actor = actor, executor = executor,
        call = function(op: string, request: unknown): (unknown, error?)
            return executor:call("app:work_call", { op = op, board_id = board_id, request = request })
        end,
    }
end

-- fresh_prefix is an item key prefix no other board holds; prefixes are unique per installation.
function M.fresh_prefix(): string
    local hex = (uuid.v4()):gsub("-", ""):upper():sub(1, 8)
    return "W" .. hex
end

-- declaration returns the reference declaration under a key prefix, with a deep copy so tests may edit it.
function M.declaration(prefix: string): { [string]: unknown }
    local copy = json.decode(json.encode(M.DECLARATION)) :: { [string]: unknown }
    copy.key_prefix = prefix
    return copy
end

-- create runs Work's public create as the actor; a work administrator group is lent for the call
-- when the actor holds none, so a member may own a board it could not create today.
local function create(actor: security.Actor, policy: string?, declaration: unknown): { [string]: unknown }
    local meta = actor:meta()
    local groups = meta.security_groups :: { string }
    local member = true
    for _, group in ipairs(groups) do if group == actors.ADMIN then member = false end end
    local creator = actor
    if member then
        local lent = { actors.ADMIN }
        for _, group in ipairs(groups) do lent[#lent + 1] = group end
        actors.set_groups(actor:id(), lent)
        meta.security_groups = lent
        creator = assert(security.new_actor(actor:id(), meta))
    end
    local executor = actors.executor(creator, actors.scope(creator, policy))
    local key = uuid.v4()
    local created, err = executor:call("app:work_call", { op = "create",
        request = { idempotency_key = key, title = "Fixture board", declaration = declaration } })
    if member then actors.set_groups(actor:id(), groups) end
    assert(created, tostring(err))
    assert(created.generation == 1, "schema generation")
    created.create_key = key
    return created :: { [string]: unknown }
end

-- board(opts?) creates a board through the contract's create method as a fresh work administrator,
-- or as opts.actor; returns a handle whose call(op, request) runs as that actor. A bare board's first
-- generation declares only its key prefix. A board of a given actor routes apply_schema through a
-- work administrator it grants full board access.
function M.board(opts: { bare: boolean?, declaration: unknown?, actor: security.Actor?, policy: string?, tools: boolean? }?): Handle
    local tools = opts and opts.tools and "app.security:work_tools" or nil
    local actor = opts and opts.actor or actors.user(true, tools)
    local prefix = M.fresh_prefix()
    local declaration = opts and opts.declaration or M.declaration(prefix)
    if opts and opts.declaration then prefix = (opts.declaration :: { [string]: unknown }).key_prefix :: string end
    if opts and opts.bare then declaration = { key_prefix = prefix } end
    local created = create(actor, opts and opts.policy, declaration)
    local h = handle_for(actor, created.board_id :: string, prefix, actors.executor(actor, actors.scope(actor, opts and opts.policy)))
    h.create_key = created.create_key :: string
    if not (opts and opts.actor) then return h end
    local admin_actor = actors.user(true)
    local admin = handle_for(admin_actor, h.id, prefix, actors.executor(admin_actor, actors.scope(admin_actor)))
    assert(h.call("grant", { subject_id = admin.actor:id(), mask = 15 }))
    local owner_call = h.call
    h.call = function(op: string, request: unknown): (unknown, error?)
        if op == "apply_schema" then return admin.call(op, request) end
        return owner_call(op, request)
    end
    return h
end

-- workflow_board creates a board with the workflow declaration under a fresh prefix.
function M.workflow_board(): Handle
    return M.board({ declaration = M.workflow(M.fresh_prefix()) })
end

-- person is a user principal value.
function M.person(id: string): { [string]: string }
    return { kind = "user", id = id }
end

-- user returns a call against the given board and the persisted caller id.
function M.user(h: Handle?, role: string?, extra_policy: string?): (Call, string)
    local actor = role == "outsider" and actors.outsider() or actors.user(role ~= "member")
    local executor = actors.executor(actor, actors.scope(actor, extra_policy))
    local call = function(op: string, request: unknown): (unknown, error?)
        return executor:call("app:work_call", { op = op, board_id = h and h.id or nil, request = request })
    end
    return call, actor:id()
end

function M.count(db: sql.DB | sql.Transaction, statement: string, params: { unknown }): integer
    local rows = assert(db:query(statement, params))
    return assert(math.tointeger(rows[1].n))
end

return M
