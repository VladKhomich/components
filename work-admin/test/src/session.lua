-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Sessions holding exactly the scope an installation composes for a role: a
-- platform member or a user outside every group. A session reaches the board
-- contract through the harness caller and the HTTP endpoints through a bearer
-- token, the way the pages do.
local security = require("security")
local contract = require("contract")
local execution_identity = require("execution_identity")
local funcs = require("funcs")
local json = require("json")
local http_client = require("http_client")
local gateway = require("gateway")
local actors = require("actors")
local test = require("test")

local M = {}

type Json = { [string]: unknown }
type Reply = { status: number, body: Json }
type Session = {
    id: string,
    actor: security.Actor,
    call: (string, unknown, string?) -> (unknown, error?),
    get: (string) -> Reply,
    post: (string, unknown) -> Reply,
    post_raw: (string, string) -> Reply,
    put: (string, unknown) -> Reply,
    allows: (string, string) -> boolean,
}
M.Session = Session
M.Reply = Reply

-- get sends one GET to the harness API with the given bearer token, or none.
function M.get(path: string, token: string?): Reply
    local headers: { [string]: string } = { ["Content-Type"] = "application/json" }
    if token then headers.Authorization = "Bearer " .. token end
    local res, err = http_client.request("GET", gateway.url("/api/v1" .. path), { headers = headers })
    assert(not err and res, tostring(err))
    local decoded: unknown = res.body ~= "" and json.decode(res.body) or {}
    return { status = res.status_code, body = decoded :: Json }
end

local function open(actor: security.Actor, scope: security.Scope): Session
    local caller = assert(security.policy("app:caller_only"))
    local executor = funcs.new():with_actor(actor):with_scope(scope:with(caller))
    local tokens = assert(security.token_store("kickside.users.security:tokens"))
    local token = assert(tokens:create(actor, scope, { expiration = "1h" }))
    local restored_actor, restored_scope = tokens:validate(token)
    assert(restored_actor and restored_scope, "stored session validates")
    assert(restored_scope:evaluate(actor, "access", "kickside.work.admin.api:options.endpoint") == scope:evaluate(actor, "access", "kickside.work.admin.api:options.endpoint"), "stored session preserves module capability")
    tokens:close()
    local function send(method: string, path: string, body: string): Reply
        local res, err = http_client.request(method, gateway.url("/api/v1" .. path), { headers = { ["Content-Type"] = "application/json", Authorization = "Bearer " .. token }, body = body })
        assert(not err and res, tostring(err))
        return { status = res.status_code, body = json.decode(res.body) :: Json }
    end
    return {
        id = actor:id(), actor = actor,
        allows = function(action: string, resource: string): boolean return scope:evaluate(actor, action, resource) == "allow" end,
        call = function(op: string, request: unknown, board_id: string?): (unknown, error?)
            return executor:call("app:work_call", { op = op, board_id = board_id, request = request })
        end,
        get = function(path: string): Reply return M.get(path, token) end,
        post = function(path: string, body: unknown): Reply return send("POST", path, json.encode(body)) end,
        post_raw = function(path: string, body: string): Reply return send("POST", path, body) end,
        put = function(path: string, body: unknown): Reply return send("PUT", path, json.encode(body)) end,
    }
end

function M.admin(work_tools: boolean?): Session
    local actor = actors.admin(work_tools)
    local session = open(actor, actors.scope(actor))
    local boards, err = session.call("list", { limit = 1 })
    assert(boards, "Work board listing is unavailable to the admin session: " .. tostring(err))
    return session
end

function M.member(work_tools: boolean?): Session
    local actor = actors.member(work_tools)
    return open(actor, actors.scope(actor))
end

-- outsider is a user outside every module group.
function M.outsider(): Session
    local actor = actors.outsider()
    return open(actor, actors.scope(actor))
end

-- scope_probe reports the member capability through the public installation boundary.
function M.scope_probe(): (unknown, error?)
    return actors.resolve(assert(security.actor()))
end

local function define_scope_tests()
    test.describe("installation scope resolution", function()
        test.it("uses active passwordless Users accounts for Work Admin members", function()
            local member = M.member()
            local users = assert(assert(contract.get("kickside.users:user_provisioning")):open())
            local found = assert(users:get_user({ identifier = member.id }))
            test.is_true(found.ok, found.error)
            test.eq(found.user.status, "active")
            test.is_false(found.user.has_password)
            test.is_false(found.user.provisioning_pending)
        end)

        test.it("resolves member capability with public identity authority only", function()
            local actor = actors.member()
            local policy = assert(security.policy("app:public_identity_only"))
            local executor = funcs.new():with_actor(actor):with_scope(assert(security.new_scope({ policy })))
            local resolved, err = executor:call("app:member_scope_probe")
            test.is_nil(err, tostring(err))
            assert(resolved)
            local scope = assert(execution_identity.scope_from_groups(resolved.scope_groups or {}, resolved.scope_policy_ids or {}))
            test.eq(scope:evaluate(actor, "access", "kickside.work.admin.api:options.endpoint"), "allow")
        end)
    end)
end

M.run = test.run_cases(define_scope_tests)

return M
