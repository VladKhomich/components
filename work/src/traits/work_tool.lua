-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")
local ctx = require("ctx")
local board_client = require("board_client")
local work = require("work")
local M = {}

local function run(method: string, args: types.Map, board_context: boolean, name: work.ContractName?): (types.Map?, error?)
    local input: types.Map = {}
    for key, value in pairs(args) do input[key] = value end
    if board_context and input.board_id == nil then input.board_id = ctx.get("board_id") end
    local out, err = board_client.call(method, input, name)
    if err then return nil, err end
    local result = out :: types.Map
    result.success = true
    return result, nil
end
function M.list_boards(args: types.Map): (types.Map?, error?) return run("list", args, false) end
function M.get_schema(args: types.Map): (types.Map?, error?) return run("get_schema", args, true) end
function M.find_items(args: types.Map): (types.Map?, error?) return run("query", args, true) end
function M.get_item(args: types.Map): (types.Map?, error?) return run("get", args, true) end
function M.count(args: types.Map): (types.Map?, error?) return run("count", args, true) end
function M.explain(args: types.Map): (types.Map?, error?) return run("explain", args, true) end
function M.list_history(args: types.Map): (types.Map?, error?) return run("list_history", args, true) end
function M.get_time_in_state(args: types.Map): (types.Map?, error?) return run("get_time_in_state", args, true) end
function M.list_links(args: types.Map): (types.Map?, error?) return run("list_links", args, true) end
function M.list_stage_runs(args: types.Map): (types.Map?, error?) return run("list_stage_runs", args, true) end
function M.list_comments(args: types.Map): (types.Map?, error?) return run("list_comments", args, true) end
function M.list_changes(args: types.Map): (types.Map?, error?) return run("list_changes", args, true) end
function M.bulk_status(args: types.Map): (types.Map?, error?) return run("bulk_status", args, true) end
function M.move_status(args: types.Map): (types.Map?, error?) return run("move_status", args, true) end
function M.list_packs(args: types.Map): (types.Map?, error?) return run("list_packs", args, false) end
function M.list_views(args: types.Map): (types.Map?, error?) return run("list", args, true, "view") end
function M.get_view(args: types.Map): (types.Map?, error?) return run("get", args, false, "view") end
function M.run_view(args: types.Map): (types.Map?, error?) return run("run", args, false, "view") end
function M.apply(args: types.Map): (types.Map?, error?) return run("apply", args, true) end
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
function M.approve(args: types.Map): (types.Map?, error?) return run("approve", args, true) end
function M.report(args: types.Map): (types.Map?, error?) return run("report", args, true) end
function M.bulk(args: types.Map): (types.Map?, error?) return run("bulk", args, true) end
function M.cancel_bulk(args: types.Map): (types.Map?, error?) return run("cancel_bulk", args, true) end
function M.create_view(args: types.Map): (types.Map?, error?) return run("create", args, true, "view") end
function M.save_view(args: types.Map): (types.Map?, error?) return run("save", args, false, "view") end
function M.rename_view(args: types.Map): (types.Map?, error?) return run("rename", args, false, "view") end
function M.delete_view(args: types.Map): (types.Map?, error?) return run("delete", args, false, "view") end
function M.create_board(args: types.Map): (types.Map?, error?) return run("create", args, false) end
function M.update_board(args: types.Map): (types.Map?, error?) return run("update", args, true) end
function M.plan_schema(args: types.Map): (types.Map?, error?) return run("plan_schema", args, true) end
function M.apply_schema(args: types.Map): (types.Map?, error?) return run("apply_schema", args, true) end
function M.pack_plan(args: types.Map): (types.Map?, error?) return run("pack_plan", args, true) end
function M.pack_apply(args: types.Map): (types.Map?, error?) return run("pack_apply", args, true) end
function M.configure_plugin(args: types.Map): (types.Map?, error?) return run("configure_plugin", args, true) end
function M.plan_move(args: types.Map): (types.Map?, error?) return run("plan_move", args, true) end
function M.move(args: types.Map): (types.Map?, error?) return run("move", args, true) end
function M.schema_options(args: types.Map): (types.Map?, error?) return run("schema_options", args, true) end
function M.resume_migration(args: types.Map): (types.Map?, error?) return run("resume_migration", args, true) end
function M.list_pack_boards(args: types.Map): (types.Map?, error?) return run("list", args, false, "packs") end
return M
