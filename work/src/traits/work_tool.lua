-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")
local ctx = require("ctx")
local board_client = require("board_client")
local work = require("work")
local M = {}

local function tool<Client>(open: () -> (Client?, error?),
    invoke: (Client, types.Map) -> (unknown, error?), board_context: boolean?): (types.Map) -> (types.Map?, error?)
    return function(args: types.Map): (types.Map?, error?)
        local input: types.Map = {}
        for key, value in pairs(args) do input[key] = value end
        if board_context and input.board_id == nil then input.board_id = ctx.get("board_id") end
        local client, err = open()
        if not client then return nil, err end
        local out, call_err = invoke(client, input)
        if call_err then return nil, call_err end
        local result = out :: types.Map
        result.success = true
        return result, nil
    end
end

M.list_boards = tool(board_client.board, function(handle, input) return handle:list(input :: work.ListRequest) end)
M.get_schema = tool(board_client.board, function(handle, input) return handle:get_schema(input :: work.SchemaGetRequest) end, true)
M.find_items = tool(board_client.board, function(handle, input) return handle:query(input :: work.QueryRequest) end, true)
M.get_item = tool(board_client.board, function(handle, input) return handle:get(input :: work.GetRequest) end, true)
M.count = tool(board_client.board, function(handle, input) return handle:count(input :: work.QueryRequest) end, true)
M.explain = tool(board_client.board, function(handle, input) return handle:explain(input :: work.QueryRequest) end, true)
M.list_history = tool(board_client.board, function(handle, input) return handle:list_history(input :: work.HistoryRequest) end, true)
M.get_time_in_state = tool(board_client.board, function(handle, input) return handle:get_time_in_state(input :: work.TimeInStateRequest) end, true)
M.list_links = tool(board_client.board, function(handle, input) return handle:list_links(input :: work.LinksRequest) end, true)
M.list_stage_runs = tool(board_client.board, function(handle, input) return handle:list_stage_runs(input :: work.StageRunsRequest) end, true)
M.list_comments = tool(board_client.board, function(handle, input) return handle:list_comments(input :: work.CommentsRequest) end, true)
M.list_changes = tool(board_client.board, function(handle, input) return handle:list_changes(input :: work.ChangesRequest) end, true)
M.bulk_status = tool(board_client.board, function(handle, input) return handle:bulk_status(input :: work.OperationLocator) end, true)
M.move_status = tool(board_client.board, function(handle, input) return handle:move_status(input :: work.OperationLocator) end, true)
M.list_packs = tool(board_client.board, function(handle, input) return handle:list_packs(input :: {}) end)
M.list_views = tool(board_client.view, function(handle, input) return handle:list(input :: work.ListViewsRequest) end, true)
M.get_view = tool(board_client.view, function(handle, input) return handle:get(input :: { view_id: string }) end)
M.run_view = tool(board_client.view, function(handle, input) return handle:run(input :: work.RunViewRequest) end)
M.apply = tool(board_client.board, function(handle, input) return handle:apply(input :: work.ApplyRequest) end, true)
local function apply_only(args: types.Map, operation: string): (types.Map?, error?)
    if type(args.ops) == "table" then
        for _, op in pairs(args.ops :: types.Map) do
            if type(op) ~= "table" or (op :: types.Map).op ~= operation then
                return nil, errors.new({
                    kind = errors.INVALID,
                    message = "This tool accepts only " .. operation .. " operations. Use WorkApply for mixed batches.",
                    details = { code = "tool_operation_mismatch" },
                })
            end
        end
    end
    return M.apply(args)
end
function M.transition(args: types.Map): (types.Map?, error?) return apply_only(args, "transition") end
function M.comment(args: types.Map): (types.Map?, error?) return apply_only(args, "comment") end
M.approve = tool(board_client.board, function(handle, input) return handle:approve(input :: work.ApproveRequest) end, true)
M.report = tool(board_client.board, function(handle, input) return handle:report(input :: work.ReportRequest) end, true)
M.bulk = tool(board_client.board, function(handle, input) return handle:bulk(input :: work.BulkRequest) end, true)
M.cancel_bulk = tool(board_client.board, function(handle, input) return handle:cancel_bulk(input :: work.OperationLocator) end, true)
M.create_view = tool(board_client.view, function(handle, input) return handle:create(input :: work.CreateViewRequest) end, true)
M.save_view = tool(board_client.view, function(handle, input) return handle:save(input :: work.SaveViewRequest) end)
M.rename_view = tool(board_client.view, function(handle, input) return handle:rename(input :: work.RenameViewRequest) end)
M.delete_view = tool(board_client.view, function(handle, input) return handle:delete(input :: { view_id: string }) end)
M.create_board = tool(board_client.board, function(handle, input) return handle:create(input :: work.CreateRequest) end)
M.update_board = tool(board_client.board, function(handle, input) return handle:update(input :: work.UpdateRequest) end, true)
M.plan_schema = tool(board_client.board, function(handle, input) return handle:plan_schema(input :: work.SchemaRequest) end, true)
M.apply_schema = tool(board_client.board, function(handle, input) return handle:apply_schema(input :: work.SchemaRequest) end, true)
M.pack_plan = tool(board_client.board, function(handle, input) return handle:pack_plan(input :: work.PackRequest) end, true)
M.pack_apply = tool(board_client.board, function(handle, input) return handle:pack_apply(input :: work.PackRequest) end, true)
M.configure_plugin = tool(board_client.board, function(handle, input) return handle:configure_plugin(input :: work.ConfigureRequest) end, true)
M.plan_move = tool(board_client.board, function(handle, input) return handle:plan_move(input :: work.MoveRequest) end, true)
M.move = tool(board_client.board, function(handle, input) return handle:move(input :: work.MoveRequest) end, true)
M.schema_options = tool(board_client.board, function(handle, input) return handle:schema_options(input :: { board_id: string }) end, true)
M.resume_migration = tool(board_client.board, function(handle, input) return handle:resume_migration(input :: work.ResumeMigrationRequest) end, true)
M.list_pack_boards = tool(board_client.packs, function(handle, input) return handle:list(input :: { pack: string?, limit: integer?, after: integer? }) end)
return M
