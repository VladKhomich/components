-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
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
local bulk = require("bulk")
local move = require("move")
local process = require("process")
local M = {}

local function run_on_board<Request, Result>(method: string, input: unknown, call: (Request) -> (Result?, error?)): (Result?, error?)
    local err = requests.parse(method, input)
    if err then return nil, err end
    local request = input :: work.Row
    local id, lerr = boards.resolve(request.board_id :: string?)
    if lerr or not id then return nil, lerr end
    request.board_id = id
    return call(request :: Request)
end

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
    return run_on_board("get_schema", input, schema.get_schema)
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
    return run_on_board("plan_schema", input, schema_commands.plan_schema)
end

function M.apply_schema(input: unknown): (work.SchemaResult?, error?)
    return run_on_board("apply_schema", input, schema_commands.apply_schema)
end

function M.resume_migration(input: unknown): (work.ResumeMigrationResult?, error?)
    return run_on_board("resume_migration", input, schema_commands.resume_migration)
end

function M.apply(input: unknown): (work.ApplyResult?, error?)
    local err = requests.parse("apply", input)
    if err then return nil, err end
    return apply_ops.apply(input :: work.ApplyRequest)
end

function M.plugin_feed(input: unknown): (work.PluginFeed?, error?)
    local err = requests.parse("plugin_feed", input)
    if err then return nil, err end
    return feed.page(input :: work.PluginFeedRequest)
end

function M.list_changes(input: unknown): (work.ChangesResult?, error?)
    return run_on_board("list_changes", input, feeds.list_changes)
end

function M.list_history(input: unknown): (work.HistoryResult?, error?)
    return run_on_board("list_history", input, history.list_history)
end

function M.get_time_in_state(input: unknown): (work.TimeInStateResult?, error?)
    return run_on_board("get_time_in_state", input, items.get_time_in_state)
end

function M.query(input: unknown): (work.QueryResult?, error?)
    local err = requests.parse("query", input)
    if err then return nil, err end
    return cross_board.query(input :: work.QueryRequest)
end

function M.count(input: unknown): (work.CountResult?, error?)
    return run_on_board("count", input, query.count)
end

function M.list_links(input: unknown): (work.LinksResult?, error?)
    return run_on_board("list_links", input, related.list_links)
end

function M.list_comments(input: unknown): (work.CommentsResult?, error?)
    return run_on_board("list_comments", input, related.list_comments)
end

function M.list_stage_runs(input: unknown): (work.StageRunsResult?, error?)
    return run_on_board("list_stage_runs", input, stage_runs.list)
end

function M.explain(input: unknown): (work.ExplainResult?, error?)
    return run_on_board("explain", input, query.explain)
end

function M.configure_plugin(input: unknown): (work.ConfigureResult?, error?)
    return run_on_board("configure_plugin", input, configure.configure_plugin)
end

local function run_process(method: string, input: unknown): (work.ApplyResult?, error?)
    local err = requests.parse(method, input)
    if err then return nil, err end
    return process.run(method, input :: { [string]: unknown })
end

function M.approve(input: unknown): (work.ApplyResult?, error?) return run_process("approve", input) end
function M.report(input: unknown): (work.ApplyResult?, error?) return run_process("report", input) end

function M.bulk(input: unknown): (work.OperationStatus?, error?)
    return run_on_board("bulk", input, bulk.start)
end

function M.bulk_status(input: unknown): (work.OperationStatus?, error?)
    return run_on_board("bulk_status", input, bulk.status)
end

function M.cancel_bulk(input: unknown): (work.OperationStatus?, error?)
    return run_on_board("cancel_bulk", input, bulk.cancel)
end

function M.plan_move(input: unknown): (work.MovePlan?, error?)
    return run_on_board("plan_move", input, move.plan)
end

function M.move(input: unknown): (work.OperationStatus?, error?)
    return run_on_board("move", input, move.start)
end

function M.move_status(input: unknown): (work.OperationStatus?, error?)
    return run_on_board("move_status", input, move.status)
end
return M
