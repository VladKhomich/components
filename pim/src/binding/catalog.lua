-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- kickside.pim:catalog service methods: the one surface tools, Blocks, HTTP
-- endpoints and other modules call. Each method runs under the caller's
-- identity, parses its request against the method's input schema, and maps onto
-- the writer, reader or catalog lifecycle service.
local product_commands = require("product_commands")
local proposal_commands = require("proposal_commands")
local schema_commands = require("schema_commands")
local products = require("products")
local schema_reads = require("schema_reads")
local history = require("history")
local plugins = require("plugins")
local feeds = require("feeds")
local release_reads = require("release_reads")
local create = require("create")
local locate = require("locate")
local requests = require("requests")
local plugin_feed = require("plugin_feed")
local types = require("types")
local wait = require("wait")
local ui_app = require("ui_app")
local assets = require("assets")

local M = {}

local function addressed(input: unknown): string?
    if type(input) ~= "table" then return nil end
    local id = (input :: { [string]: unknown }).catalog_id
    return type(id) == "string" and id or nil
end

-- with_catalog parses the request against method's input schema, then
-- resolves the addressed catalog (explicit, or the caller's only one) before
-- the method runs.
local function with_catalog<I, R>(method: string, fn: (string, I) -> (R?, error?)): (unknown) -> (R?, error?)
    return function(input: unknown): (R?, error?)
        local perr = requests.parse(method, input)
        if perr then return nil, perr end
        local id, lerr = locate.resolve(addressed(input))
        if lerr or not id then return nil, lerr end
        local out, err = fn(id, input :: I)
        if err or out == nil then return nil, err end
        return requests.output(method, out)
    end
end

function M.create(input: unknown): (types.CreateResult?, error?)
    local perr = requests.parse("create", input)
    if perr then return nil, perr end
    local request = input :: types.CreateRequest
    return create.create(request)
end

function M.list(input: unknown): (types.ListResult?, error?)
    local perr = requests.parse("list", input)
    if perr then return nil, perr end
    local request = (input or {}) :: types.ListRequest
    local catalogs, err, after = locate.readable(request.limit, request.after, nil, request)
    if err or not catalogs then return nil, err end
    return { catalogs = catalogs, after = after }, nil
end

function M.get_catalog(input: unknown): (types.CatalogSummary?, error?)
    local perr = requests.parse("get_catalog", input)
    if perr then return nil, perr end
    local request = input :: types.CatalogRef
    return locate.summary(request.catalog_id)
end
M.get_schema = with_catalog("get_schema", schema_reads.get_schema)
M.policy_defaults = with_catalog("policy_defaults", schema_reads.policy_defaults)
M.plan_schema = with_catalog("plan_schema", schema_commands.plan_schema)
M.apply_schema = with_catalog("apply_schema", schema_commands.apply_schema)
M.configure_plugin = with_catalog("configure_plugin", schema_commands.configure_plugin)
M.plugin_context = with_catalog("plugin_context", function(id: string, input: { plugin: string }): (types.PluginContext?, error?)
    return plugins.context(id, input.plugin)
end)
M.plugin_feed = with_catalog("plugin_feed", plugin_feed.page)
M.get = with_catalog("get", products.get)
M.query = with_catalog("query", products.query)
M.list_terms = with_catalog("list_terms", schema_reads.list_terms)
M.schema_options = with_catalog("schema_options", schema_reads.schema_options)
M.list_history = with_catalog("list_history", history.history)
M.apply = with_catalog("apply", product_commands.apply)
M.propose = with_catalog("propose", proposal_commands.propose)
M.decide = with_catalog("decide", proposal_commands.decide)
M.list_proposals = with_catalog("list_proposals", history.proposals)
M.release = with_catalog("release", product_commands.release)
M.withdraw = with_catalog("withdraw", product_commands.withdraw)
M.rebuild = with_catalog("rebuild", schema_commands.rebuild)
M.list_links = with_catalog("list_links", history.links)
M.explain = with_catalog("explain", products.explain)
M.list_changes = with_catalog("list_changes", feeds.changes)
M.list_publications = with_catalog("list_publications", feeds.publications)
M.get_release = with_catalog("get_release", release_reads.get_release)
M.get_model_release = with_catalog("get_model_release", release_reads.get_model_release)
M.wait_for_product = with_catalog("wait_for_product", wait.product)
M.list_releases = with_catalog("list_releases", release_reads.releases)
M.update = with_catalog("update", function(id: string, request: types.UpdateRequest): (types.UpdateResult?, error?)
    return ui_app.update(id, request.ui_app)
end)
M.adopt_asset = with_catalog("adopt_asset", function(id: string, request: { upload_id: string }): (types.JsonObject?, error?)
    local version, err = assets.adopt(id, request.upload_id)
    if err or not version then return nil, err end
    return { asset = { ref = { "asset", version } } }, nil
end)

return M
