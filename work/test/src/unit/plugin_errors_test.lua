-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local authoring = require("authoring")
local catalog = require("catalog")
local guards = require("guards")
local registry = require("registry")
local scopes = require("scopes")
local search = require("search")
local types = require("types")

local outage = errors.new({ kind = errors.INTERNAL, retryable = true,
    message = "plugin host failed", details = { code = "plugin_host_failure" } })

local function check_error(err: error?)
    local failure = assert(err)
    test.eq(failure:kind(), outage:kind())
    test.eq(failure:details().code, outage:details().code)
    test.eq(failure:retryable(), outage:retryable())
end

return { run = test.run_cases(function()
    test.describe("Work plugin errors", function()
        test.it("returns a describe failure during guard validation and evaluation", function()
            local guard = "app:guard_probe"
            local compiled = { plugins = { { use = "app:plugin_probe" } },
                processes = { { states = { { invariants = { guard } } } } } } :: types.Compiled
            local board = { compiled = compiled } :: types.Board
            local load = catalog.load
            catalog.load = function() return nil, outage end
            local validation_err = guards.validate(compiled)
            local allowed, findings, evaluation_err = guards.evaluate(board, {} :: types.Item, nil, { guard })
            catalog.load = load

            check_error(validation_err)
            check_error(evaluation_err)
            test.is_false(allowed)
            test.is_nil(findings)
            test.is_nil(assert(board.guard_declarations).app)
        end)

        test.it("treats an uninstalled plugin as absent during guard validation", function()
            local compiled = { plugins = { { use = "app:plugin_probe" } },
                processes = { { states = { { invariants = { "app:guard_probe" } } } } } } :: types.Compiled
            local load = catalog.load
            catalog.load = function() return nil, errors.new({ kind = errors.INVALID, message = "plugin missing",
                details = { code = "unknown_plugin" } }) end
            local err = guards.validate(compiled)
            catalog.load = load

            test.eq(assert(err):kind(), errors.INVALID)
            test.eq(err:details().code, "plugin_seam_unowned")
        end)

        test.it("returns a describe failure when looking up an inactive field type", function()
            local binding = "app.work_plugin_errors:plugin"
            local owner = "app:work_plugin_errors_test"
            local changes = assert(registry.overlay(owner)):changes()
            changes:create({ id = binding, kind = "contract.binding", data = { contracts = {
                { contract = "kickside.work:plugin", methods = { describe = "app:accept_plugin_config",
                    validate_config = "app:accept_plugin_config", attached = "app:accept_plugin_config",
                    detached = "app:accept_plugin_config" } },
            } } })
            assert(changes:apply())

            local load = catalog.load
            catalog.load = function() return nil, outage end
            local err = catalog.inactive_type("app.work_plugin_errors:field", false)
            catalog.load = function() return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "plugin is not admitted",
                details = { code = "plugin_not_admitted" } }) end
            local absent = catalog.inactive_type("app.work_plugin_errors:field", false)
            catalog.load = load

            changes = assert(registry.overlay(owner)):changes()
            changes:delete(binding)
            assert(changes:apply())

            check_error(err)
            test.eq(absent:kind(), errors.INVALID)
            test.eq(absent:details().code, "unknown_type")
        end)

        test.it("returns unexpected scope and resolver lookup failures", function()
            local id = "app:scope_probe"
            local reader = { plugins = {} } :: types.Reader
            local compiled = { plugins = {} } :: types.Compiled
            local scope_open, search_open = scopes.open, search.open
            local absent = errors.new({ kind = errors.UNAVAILABLE, message = "scope binding missing",
                details = { code = "scope_unavailable" } })
            scopes.open = function() return nil, outage end
            local choice, admit_err = scopes.admit(reader, { id = id })
            local scope_err = scopes.validate_adoption(compiled, id)
            scopes.open = function() return nil, absent end
            search.open = function() return nil, outage end
            local search_err = scopes.validate_adoption(compiled, id)
            search.open = function() return nil, errors.new({ kind = errors.NOT_FOUND, message = "resolver missing" }) end
            local missing = scopes.validate_adoption(compiled, id)
            scopes.open, search.open = scope_open, search_open

            test.is_nil(choice)
            check_error(admit_err)
            check_error(scope_err)
            check_error(search_err)
            test.eq(assert(missing):kind(), errors.INVALID)
            test.eq(missing:details().code, "unknown_scope")
        end)

        test.it("returns lookup failures instead of partial authoring options", function()
            local plugin = { guards = {}, ui_apps = {},
                scopes = { { id = "app:scope_probe", title = "Scope", plugin = "app:plugin_probe", reads = {} } },
                search_resolvers = { { id = "app:search_probe", title = "Search", plugin = "app:plugin_probe", reads = {} } },
            } :: types.Plugin
            local plugins = { ["app:plugin_probe"] = plugin }
            local scope_open, search_open = scopes.open, search.open
            local denied = errors.new({ kind = errors.PERMISSION_DENIED, message = "scope is not admitted" })
            local unavailable = errors.new({ kind = errors.UNAVAILABLE, message = "resolver is unavailable",
                details = { code = "search_resolver_unavailable" } })
            scopes.open = function() return nil, outage end
            search.open = function() return nil, unavailable end
            local scope_options, scope_err = authoring.list(plugins)
            scopes.open = function() return nil, denied end
            search.open = function() return nil, outage end
            local search_options, search_err = authoring.list(plugins)
            search.open = function() return nil, unavailable end
            local absent_options, absent_err = authoring.list(plugins)
            scopes.open, search.open = scope_open, search_open

            test.is_nil(scope_options)
            check_error(scope_err)
            test.is_nil(search_options)
            check_error(search_err)
            test.is_nil(absent_err)
            test.eq(#assert(absent_options).scopes, 0)
        end)
    end)
end) }
