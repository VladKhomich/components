-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Creates boards under a persisted harness actor and runs work operations as it.
local security = require("security")
local funcs = require("funcs")
local uuid = require("uuid")
local json = require("json")
local actors = require("actors")

local M = {}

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

type Call = (string, unknown) -> (unknown, error?)
type Handle = { id: string, prefix: string, actor: security.Actor, executor: unknown, call: Call }
M.Handle = Handle

local function handle_for(actor: security.Actor, board_id: string, prefix: string): Handle
    local scope = assert(security.new_scope({ assert(security.policy("app:user")) }))
    local executor = funcs.new():with_actor(actor):with_scope(scope)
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

-- board(opts?) creates a board through the contract's create method as a fresh
-- actor (outside the work administrator group when member_only); returns a handle whose
-- call(op, request) runs as that actor.
function M.board(opts: { declaration: unknown? }?): Handle
    local actor = actors.make(uuid.v4())
    local prefix = M.fresh_prefix()
    local declaration = opts and opts.declaration or M.declaration(prefix)
    local scope = assert(security.new_scope({ assert(security.policy("app:user")) }))
    local executor = funcs.new():with_actor(actor):with_scope(scope)
    local created, err = executor:call("app:work_call", { op = "create",
        request = { idempotency_key = "fixture", title = "Fixture board", declaration = declaration } })
    assert(created, tostring(err))
    assert(created.generation == 1, "schema generation")
    return handle_for(actor, created.board_id, declaration.key_prefix)
end

-- user(h, policies?) returns a call function that runs operations on h's board (any board
-- when h is nil) as a new actor, and that actor's id. The caller's scope holds the given policies, by
-- default the permissive harness policy. A member_only actor is outside the work administrator group.
function M.user(h: Handle?, policies: { string }?, member_only: boolean?): (Call, string)
    local id = (uuid.v4())
    local actor = actors.make(id, member_only)
    local list = {}
    for _, name in ipairs(policies or { "app:user" }) do list[#list + 1] = assert(security.policy(name)) end
    local scope = assert(security.new_scope(list))
    local executor = funcs.new():with_actor(actor):with_scope(scope)
    local call = function(op: string, request: unknown): (unknown, error?)
        return executor:call("app:work_call", { op = op, board_id = h and h.id or nil, request = request })
    end
    return call, actor:id()
end

return M
