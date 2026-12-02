-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local registry = require("registry")
local funcs = require("funcs")

local function placements_with_binding(kind: string, refusal: string)
    local source = assert(registry.get("kickside.work.read:placements"))
    local target, binding = "app:placements_open_probe", "app:placements_binding_stub"
    local data = source.data
    data.method = "list"
    data.imports[kind == "operand" and "operands" or "scopes"] = binding
    local changes = assert(registry.snapshot()):changes()
    changes:create({id = binding, kind = "library.lua", data = {source = [[
        return {open = function(id)
            local kind = errors[id:match("^app:(.+)$")]
            return nil, errors.new({kind = kind, retryable = kind == errors.UNAVAILABLE,
                message = "fixture binding refused", details = {code = "fixture_binding_refused"}})
        end}
    ]]}})
    changes:create({id = target, kind = "function.lua", data = data})
    assert(changes:apply())
    local plugin, id = "app:fixture_plugin", "app:" .. refusal
    local result, err = funcs.call(target, {compiled = {fields = {}}}, {read = true},
        {{plugin = plugin, active = true, config = {}, lifecycle = {state = "ready"}}},
        {[plugin] = {id = plugin, operands = {id}, scopes = {{id = id, access = "read"}},
            placements = {{id = "app:fixture_filter", kind = "filter", title = "Filter", target = kind .. ":" .. id}}}})
    local cleanup = assert(registry.snapshot()):changes()
    cleanup:delete(target)
    cleanup:delete(binding)
    assert(cleanup:apply())
    return result, err
end

local function define()
    test.describe("board read surfaces", function()
        test.it("registers separate private schema, item and board readers without command dependencies", function()
            local policy = assert(registry.get("kickside.work.security:module_access"))
            for _, name in ipairs({ "schema", "items", "boards" }) do
                local id = "kickside.work.read:" .. name
                test.eq(assert(registry.get(id)).kind, "library.lua")
                for _, resource in ipairs(policy.data.policy.resources) do
                    test.is_true(resource ~= id, id .. " is internal to Work")
                end
            end
            for _, name in ipairs({ "reader", "transitions", "cross_board", "consumer_schema", "items", "schema", "boards" }) do
                local entries = assert(registry.find({ [".id"] = "kickside.work.read:" .. name }))
                for _, entry in ipairs(entries) do
                    test.is_true(name ~= "reader", "the combined reader is removed")
                    for _, imported in pairs(entry.data.imports or {}) do
                        test.is_nil(string.match(imported, "^kickside%.work%.command:"))
                    end
                end
            end
        end)
    end)
    test.describe("plugin filter placement admission", function()
        for _, kind in ipairs({"operand", "scope"}) do
            test.it("returns a retryable " .. kind .. " binding failure", function()
                local result, err = placements_with_binding(kind, "UNAVAILABLE")
                test.is_nil(result)
                test.eq(assert(err):kind(), errors.UNAVAILABLE)
                test.is_true(err:retryable())
                test.eq(err:details().code, "fixture_binding_refused")
            end)

            test.it("omits a missing or denied " .. kind .. " binding", function()
                for _, refusal in ipairs({"NOT_FOUND", "PERMISSION_DENIED"}) do
                    local result, err = placements_with_binding(kind, refusal)
                    test.is_nil(err)
                    test.eq(#assert(result), 0)
                end
            end)
        end
    end)
end

return { run = test.run_cases(define) }
