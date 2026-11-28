-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- kickside.work:board service methods: the one surface tools, Blocks, HTTP endpoints
-- and other modules call. Each method runs under the caller's identity, validates its
-- request and calls the command or read that owns it.
local schema_commands = require("schema_commands")
local apply_ops = require("apply_ops")
local query = require("query")
local schema = require("schema")
local items = require("items")
local history = require("history")
local stage_runs = require("stage_runs")
local feeds = require("feeds")
local feed = require("feed")
local work = require("work")
local create = require("create")
local boards = require("boards")
local requests = require("requests")
local related = require("related")
local configure = require("configure")
local update = require("update")
local plugin_access = require("plugin_access")

local cross_board = require("cross_board")
local M = {}

function M.create(input: unknown): (work.CreateResult?, error?)
    local err = requests.parse("create", input)
    if err then return nil, err end
    return create.create(input :: work.CreateRequest)
end

function M.update(input: unknown): (work.UpdateResult?, error?)
    local err = requests.parse("update", input)
    if err then return nil, err end
    return update.update(input :: work.UpdateRequest)
end

function M.list(input: unknown): (work.ListResult?, error?)
    local err = requests.parse("list", input)
    if err then return nil, err end
    local request = input :: work.ListRequest
    local limit, after = request.limit or 50, request.after or 0
    local page, berr = boards.readable(limit + 1, after, request.ui_app)
    if berr or not page then return nil, berr end
    local more = #page > limit
    if more then table.remove(page) end
    if request.include_counts ~= false then
        local cerr = boards.counts(page)
        if cerr then return nil, cerr end
    end
    return { boards = page, next = more and (after + limit) or nil }, nil
end

function M.get(input: unknown): (work.GetResult?, error?)
    local err = requests.parse("get", input)
    if err then return nil, err end
    local request = input :: work.GetRequest
    if request.item.key ~= nil and request.item.key ~= "" then return items.get_by_key(request) end
    local id, lerr = boards.resolve(request.board_id)
    if lerr or not id then return nil, lerr end
    return items.get(request, id)
end

function M.get_schema(input: unknown): (work.SchemaView?, error?)
    local err = requests.parse("get_schema", input)
    if err then return nil, err end
    local request = input :: work.SchemaGetRequest
    local id, lerr = boards.resolve(request.board_id)
    if lerr or not id then return nil, lerr end
    request.board_id = id
    return schema.get_schema(request)
end

function M.plugin_context(input: unknown): (work.PluginContext?, error?)
    local err = requests.parse("plugin_context", input)
    if err then return nil, err end
    return plugin_access.context(input :: work.PluginContextRequest)
end

function M.schema_options(input: unknown): (work.PluginOptions?, error?)
    local err = requests.parse("schema_options", input)
    if err then return nil, err end
    return plugin_access.options(input :: work.SchemaGetRequest)
end

function M.plan_schema(input: unknown): (work.SchemaPlanResult?, error?)
    local err = requests.parse("plan_schema", input)
    if err then return nil, err end
    local request = input :: work.SchemaRequest
    local id, lerr = boards.resolve(request.board_id)
    if lerr or not id then return nil, lerr end
    request.board_id = id
    return schema_commands.plan_schema(request)
end

function M.apply_schema(input: unknown): (work.SchemaResult?, error?)
    local err = requests.parse("apply_schema", input)
    if err then return nil, err end
    local request = input :: work.SchemaRequest
    local id, lerr = boards.resolve(request.board_id)
    if lerr or not id then return nil, lerr end
    request.board_id = id
    return schema_commands.apply_schema(request)
end

function M.resume_migration(input: unknown): (work.ResumeMigrationResult?, error?)
    local err = requests.parse("resume_migration", input)
    if err then return nil, err end
    local request = input :: work.ResumeMigrationRequest
    local id, lerr = boards.resolve(request.board_id)
    if lerr or not id then return nil, lerr end
    request.board_id = id
    return schema_commands.resume_migration(request)
end

function M.apply(input: unknown): (work.ApplyResult?, error?)
    local err = requests.parse("apply", input)
    if err then return nil, err end
    local request = input :: work.ApplyRequest
    local id, lerr = boards.resolve(request.board_id)
    if lerr or not id then return nil, lerr end
    request.board_id = id
    return apply_ops.apply(request)
end

function M.plugin_feed(input: unknown): (work.PluginFeed?, error?)
    local err = requests.parse("plugin_feed", input)
    if err then return nil, err end
    return feed.page(input :: work.PluginFeedRequest)
end

function M.list_changes(input: unknown): (work.ChangesResult?, error?)
    local err = requests.parse("list_changes", input)
    if err then return nil, err end
    local request = input :: work.ChangesRequest
    local id, lerr = boards.resolve(request.board_id)
    if lerr or not id then return nil, lerr end
    request.board_id = id
    return feeds.list_changes(request)
end

function M.list_history(input: unknown): (work.HistoryResult?, error?)
    local err = requests.parse("list_history", input)
    if err then return nil, err end
    local request = input :: work.HistoryRequest
    local id, lerr = boards.resolve(request.board_id)
    if lerr or not id then return nil, lerr end
    request.board_id = id
    return history.list_history(request)
end

function M.get_time_in_state(input: unknown): (work.TimeInStateResult?, error?)
    local err = requests.parse("get_time_in_state", input)
    if err then return nil, err end
    local request = input :: work.TimeInStateRequest
    local id, lerr = boards.resolve(request.board_id)
    if lerr or not id then return nil, lerr end
    request.board_id = id
    return items.get_time_in_state(request)
end

function M.query(input: unknown): (work.QueryResult?, error?)
    local err = requests.parse("query", input)
    if err then return nil, err end
    return cross_board.query(input :: work.QueryRequest)
end

function M.count(input: unknown): (work.CountResult?, error?)
    local err = requests.parse("count", input)
    if err then return nil, err end
    local request = input :: work.QueryRequest
    local id, lerr = boards.resolve(request.board_id)
    if lerr or not id then return nil, lerr end
    request.board_id = id
    return query.count(request)
end

function M.list_links(input: unknown): (work.LinksResult?, error?)
    local err = requests.parse("list_links", input)
    if err then return nil, err end
    local request = input :: work.LinksRequest
    local id, lerr = boards.resolve(request.board_id)
    if lerr or not id then return nil, lerr end
    request.board_id = id
    return related.list_links(request)
end

function M.list_comments(input: unknown): (work.CommentsResult?, error?)
    local err = requests.parse("list_comments", input)
    if err then return nil, err end
    local request = input :: work.CommentsRequest
    local id, lerr = boards.resolve(request.board_id)
    if lerr or not id then return nil, lerr end
    request.board_id = id
    return related.list_comments(request)
end

function M.list_stage_runs(input: unknown): (work.StageRunsResult?, error?)
    local err = requests.parse("list_stage_runs", input)
    if err then return nil, err end
    local request = input :: work.StageRunsRequest
    local id, lerr = boards.resolve(request.board_id)
    if lerr or not id then return nil, lerr end
    request.board_id = id
    return stage_runs.list(request)
end

function M.explain(input: unknown): (work.ExplainResult?, error?)
    local err = requests.parse("explain", input)
    if err then return nil, err end
    local request = input :: work.QueryRequest
    local id, lerr = boards.resolve(request.board_id)
    if lerr or not id then return nil, lerr end
    request.board_id = id
    return query.explain(request)
end

function M.configure_plugin(input: unknown): (work.ConfigureResult?, error?)
    local err = requests.parse("configure_plugin", input)
    if err then return nil, err end
    local request = input :: work.ConfigureRequest
    local id, lerr = boards.resolve(request.board_id)
    if lerr or not id then return nil, lerr end
    request.board_id = id
    return configure.configure_plugin(request)
end
return M
