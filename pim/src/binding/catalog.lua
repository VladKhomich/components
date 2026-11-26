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

local M = {}

local function addressed(input: unknown): string?
    if type(input) ~= "table" then return nil end
    local id = (input :: { [string]: unknown }).catalog_id
    return type(id) == "string" and id or nil
end

-- with_catalog parses the request against method's input schema, then
-- resolves the addressed catalog (explicit, or the caller's only one) before
-- the method runs.
local function with_catalog<R>(method: string, fn: (string, unknown) -> (R?, error?)): (unknown) -> (R?, error?)
    return function(input: unknown): (R?, error?)
        local perr = requests.parse(method, input)
        if perr then return nil, perr end
        local id, lerr = locate.resolve(addressed(input))
        if lerr or not id then return nil, lerr end
        local out, err = fn(id, input)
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

function M.get_catalog(input:unknown): (types.CatalogSummary?,error?)
    local perr=requests.parse("get_catalog",input)
    if perr then return nil,perr end
    local request: {catalog_id:string} = input :: {catalog_id:string}
    return locate.summary(request.catalog_id)
end

M.get_schema = with_catalog("get_schema", function(id: string, input: unknown): (types.SchemaView?, error?)
    return schema_reads.get_schema(id, input :: types.GetSchemaRequest)
end)

M.policy_defaults = with_catalog("policy_defaults", schema_reads.policy_defaults)

M.plan_schema = with_catalog("plan_schema", function(id: string, input: unknown): (types.SchemaPlanResult?, error?)
    local request = input :: types.SchemaRequest
    return schema_commands.plan_schema(id, request)
end)

M.apply_schema = with_catalog("apply_schema", function(id: string, input: unknown): (types.SchemaResult?, error?)
    local request = input :: types.SchemaRequest
    return schema_commands.apply_schema(id, request)
end)

M.configure_plugin = with_catalog("configure_plugin", function(id: string, input: unknown): (types.CommandResult?, error?)
    return schema_commands.configure_plugin(id, input :: types.PluginConfigRequest)
end)

M.plugin_context = with_catalog("plugin_context", function(id: string, input: unknown): (types.PluginContext?, error?)
    return plugins.context(id, (input :: { plugin: string }).plugin :: string)
end)

M.plugin_feed = with_catalog("plugin_feed", function(id: string, input: unknown): (types.PluginFeed?, error?)
    return plugin_feed.page(id, input :: types.PluginFeedRequest)
end)

M.get = with_catalog("get", function(id: string, input: unknown): (types.GetResult?, error?)
    local request = input :: types.GetRequest
    return products.get(id, request)
end)

M.query = with_catalog("query", function(id: string, input: unknown): (types.QueryResult?, error?)
    local request = input :: types.QueryRequest
    return products.query(id, request)
end)

M.list_terms = with_catalog("list_terms", function(id: string, input: unknown): (types.ListTermsResult?, error?)
    return schema_reads.list_terms(id, input :: types.ListTermsRequest)
end)

M.schema_options = with_catalog("schema_options", function(id: string, input: unknown): (types.SchemaOptions?, error?)
    return schema_reads.schema_options(id, input :: types.SchemaOptionsRequest)
end)

M.list_history = with_catalog("list_history", function(id: string, input: unknown): (types.HistoryResult?, error?)
    local request = input :: types.HistoryRequest
    return history.history(id, request)
end)

M.apply = with_catalog("apply", function(id: string, input: unknown): (types.ApplyResult?, error?)
    local request = input :: types.ApplyRequest
    return product_commands.apply(id, request)
end)

M.propose = with_catalog("propose", function(id: string, input: unknown): (types.ProposeResult?, error?)
    local request = input :: types.ProposeRequest
    return proposal_commands.propose(id, request)
end)

M.decide = with_catalog("decide", function(id: string, input: unknown): (types.DecideResult?, error?)
    local request = input :: types.DecideRequest
    return proposal_commands.decide(id, request)
end)

M.list_proposals = with_catalog("list_proposals", function(id: string, input: unknown): (types.ProposalsResult?, error?)
    local request = input :: types.ProposalsRequest
    return history.proposals(id, request)
end)

M.release = with_catalog("release", function(id: string, input: unknown): (types.ApplyResult?, error?)
    local request = input :: types.ReleaseRequest
    return product_commands.release(id, request)
end)

M.withdraw = with_catalog("withdraw", function(id: string, input: unknown): (types.ApplyResult?, error?)
    local request = input :: types.ReleaseRequest
    return product_commands.withdraw(id, request)
end)

M.rebuild = with_catalog("rebuild", function(id: string, _input: unknown): (types.RebuildResult?, error?)
    return schema_commands.rebuild(id)
end)

M.list_links = with_catalog("list_links", function(id: string, input: unknown): (types.LinksResult?, error?)
    return history.links(id, input :: types.LinksRequest)
end)

M.explain = with_catalog("explain", function(id: string, input: unknown): (types.ExplainResult?, error?)
    return products.explain(id, input :: types.ExplainRequest)
end)

M.list_changes = with_catalog("list_changes", function(id: string, input: unknown): (types.ChangesResult?, error?)
    return feeds.changes(id, input :: types.ChangesRequest)
end)

M.list_publications = with_catalog("list_publications", function(id: string, input: unknown): (types.PublicationsResult?, error?)
    return feeds.publications(id, input :: types.PublicationsRequest)
end)

M.get_release = with_catalog("get_release", function(id: string, input: unknown): (types.GetReleaseResult?, error?)
    return release_reads.get_release(id, input :: types.GetReleaseRequest)
end)

M.get_model_release = with_catalog("get_model_release", function(id: string, input: unknown): (types.ModelReleaseResult?, error?)
    return release_reads.get_model_release(id, input :: types.ModelReleaseRequest)
end)

M.wait_for_product = with_catalog("wait_for_product", function(id: string, input: unknown): (types.WaitProductResult?, error?)
    return wait.product(id, input :: types.WaitProductRequest)
end)

M.list_releases = with_catalog("list_releases", function(id: string, input: unknown): (types.ReleasesResult?, error?)
    return release_reads.releases(id, input :: types.ReleasesRequest)
end)

function M.update(input: unknown): (types.UpdateResult?, error?)
    local ui_app = require("ui_app")
    local err = requests.parse("update", input)
    if err then return nil, err end
    local request = input :: types.UpdateRequest
    local id, resolve_err = locate.resolve(request.catalog_id)
    if resolve_err or not id then return nil, resolve_err end
    return ui_app.update(id, request.ui_app)
end

function M.adopt_asset(input: unknown): (types.JsonObject?, error?)
    local assets = require("assets")
    local invalid = requests.parse("adopt_asset", input)
    if invalid then return nil, invalid end
    local request = input :: { catalog_id: string?, upload_id: string }
    local catalog_id, locate_err = locate.resolve(request.catalog_id)
    if locate_err or not catalog_id then return nil, locate_err end
    local version, err = assets.adopt(catalog_id, request.upload_id)
    if err or not version then return nil, err end
    return requests.output("adopt_asset", { asset = { ref = { "asset", version } } })
end

return M
