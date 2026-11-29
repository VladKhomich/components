-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")
local http = require("http")
local json = require("json")
local board_client = require("board_client")
local security = require("security")
local work = require("work")
local http_errors = require("http_errors")

local M = {}

local function respond(res: http.Response, status: number, body: types.Envelope)
    res:set_status(status)
    res:write_json(body)
end

local function reject(res: http.Response, err: error)
    respond(res, http_errors.classify(err), http_errors.response(err) :: types.Envelope)
end

local function invalid_json(res: http.Response)
    reject(res, errors.new({ kind = errors.INVALID, retryable = false, message = "invalid json",
        details = { code = "invalid_json" } }))
end

local function begin(): (http.Response?, http.Request?)
    local res, req = http.response(), http.request()
    if not res or not req then return nil, nil end
    res:set_content_type(http.CONTENT.JSON)
    if not security.actor() then
        local err = errors.new({ kind = errors.PERMISSION_DENIED, retryable = false, message = "authentication required",
            details = { code = "access_denied" } })
        respond(res, http.STATUS.UNAUTHORIZED, http_errors.response(err) :: types.Envelope)
        return nil, nil
    end
    return res, req
end

local function body_of(req: http.Request): types.Body?
    local text = tostring(req:body() or "")
    if text == "" then return {} end
    local decoded: unknown = json.decode(text)
    if type(decoded) ~= "table" then return nil end
    return decoded :: types.Body
end

local function endpoint<Client>(open: () -> (Client?, error?),
    run: (Client, types.Body) -> (unknown, error?), param: string?,
    query: ((http.Request, types.Body) -> ())?, decorate: ((types.Body) -> error?)?): () -> ()
    return function()
        local res, req = begin()
        if not res or not req then return end
        local input = body_of(req)
        if not input then return invalid_json(res) end
        if param then input[param] = tostring(req:param("id") or "") end
        if query then query(req, input) end
        local client, open_err = open()
        if not client then return reject(res, open_err :: error) end
        local data, err = run(client, input)
        if err then return reject(res, err) end
        if decorate then
            local decoration_err = decorate(data :: types.Body)
            if decoration_err then return reject(res, decoration_err) end
        end
        respond(res, http.STATUS.OK, { success = true, data = data })
    end
end

local function page(req: http.Request, input: types.Body)
    for _, name in ipairs({ "limit", "after" }) do
        local raw = req:query(name)
        if raw ~= nil then input[name] = tonumber(raw) or raw end
    end
end

local function board_list(req: http.Request, input: types.Body)
    page(req, input)
    input.ui_app = req:query("ui_app")
    local counts = req:query("include_counts")
    if counts == "true" then input.include_counts = true
    elseif counts == "false" then input.include_counts = false
    elseif counts ~= nil then input.include_counts = counts end
end

local function pack_list(req: http.Request, input: types.Body)
    page(req, input)
    input.pack = req:query("pack")
end

local function add_create_access(data: types.Body): error?
    local endpoint, endpoint_err = security.can("access", "kickside.work.api:create.endpoint")
    if endpoint_err then return endpoint_err end
    local can_create = false
    if endpoint then
        local allowed, err = security.can("work.board.create", "kickside.work.binding:board")
        if err then return err end
        can_create = allowed == true
    end
    data.can_create_board = can_create
end

M.list = endpoint(board_client.board, function(handle, input)
    return handle:list(input :: work.ListRequest)
end, nil, board_list)

M.create = endpoint(board_client.board, function(handle, input)
    return handle:create(input :: work.CreateRequest)
end)

M.get_schema = endpoint(board_client.board, function(handle, input)
    return handle:get_schema(input :: work.SchemaGetRequest)
end, "board_id")

M.plan_schema = endpoint(board_client.board, function(handle, input)
    return handle:plan_schema(input :: work.SchemaRequest)
end, "board_id")

M.apply_schema = endpoint(board_client.board, function(handle, input)
    return handle:apply_schema(input :: work.SchemaRequest)
end, "board_id")

M.resume_migration = endpoint(board_client.board, function(handle, input)
    return handle:resume_migration(input :: work.ResumeMigrationRequest)
end, "board_id")

M.apply = endpoint(board_client.board, function(handle, input)
    return handle:apply(input :: work.ApplyRequest)
end, "board_id")

M.get = endpoint(board_client.board, function(handle, input)
    return handle:get(input :: work.GetRequest)
end, "board_id")

M.list_changes = endpoint(board_client.board, function(handle, input)
    return handle:list_changes(input :: work.ChangesRequest)
end, "board_id")

M.list_history = endpoint(board_client.board, function(handle, input)
    return handle:list_history(input :: work.HistoryRequest)
end, "board_id")

M.get_time_in_state = endpoint(board_client.board, function(handle, input)
    return handle:get_time_in_state(input :: work.TimeInStateRequest)
end, "board_id")

M.query = endpoint(board_client.board, function(handle, input)
    return handle:query(input :: work.QueryRequest)
end, "board_id")

M.count = endpoint(board_client.board, function(handle, input)
    return handle:count(input :: work.QueryRequest)
end, "board_id")

M.list_links = endpoint(board_client.board, function(handle, input)
    return handle:list_links(input :: work.LinksRequest)
end, "board_id")

M.list_comments = endpoint(board_client.board, function(handle, input)
    return handle:list_comments(input :: work.CommentsRequest)
end, "board_id")

M.explain = endpoint(board_client.board, function(handle, input)
    return handle:explain(input :: work.QueryRequest)
end, "board_id")

M.configure_plugin = endpoint(board_client.board, function(handle, input)
    return handle:configure_plugin(input :: work.ConfigureRequest)
end, "board_id")

M.create_view = endpoint(board_client.view, function(handle, input)
    return handle:create(input :: work.CreateViewRequest)
end, "board_id")

M.save_view = endpoint(board_client.view, function(handle, input)
    return handle:save(input :: work.SaveViewRequest)
end, "view_id")

M.run_view = endpoint(board_client.view, function(handle, input)
    return handle:run(input :: work.RunViewRequest)
end, "view_id")

M.approve = endpoint(board_client.board, function(handle, input)
    return handle:approve(input :: work.ApproveRequest)
end, "board_id")

M.report = endpoint(board_client.board, function(handle, input)
    return handle:report(input :: work.ReportRequest)
end, "board_id")

M.bulk = endpoint(board_client.board, function(handle, input)
    return handle:bulk(input :: work.BulkRequest)
end, "board_id")

M.bulk_status = endpoint(board_client.board, function(handle, input)
    return handle:bulk_status(input :: work.OperationLocator)
end, "board_id")

M.cancel_bulk = endpoint(board_client.board, function(handle, input)
    return handle:cancel_bulk(input :: work.OperationLocator)
end, "board_id")

M.plan_move = endpoint(board_client.board, function(handle, input)
    return handle:plan_move(input :: work.MoveRequest)
end, "board_id")

M.move = endpoint(board_client.board, function(handle, input)
    return handle:move(input :: work.MoveRequest)
end, "board_id")

M.move_status = endpoint(board_client.board, function(handle, input)
    return handle:move_status(input :: work.OperationLocator)
end, "board_id")

M.get_view = endpoint(board_client.view, function(handle, input)
    return handle:get(input :: { view_id: string })
end, "view_id")

M.list_views = endpoint(board_client.view, function(handle, input)
    return handle:list(input :: work.ListViewsRequest)
end, "board_id")

M.rename_view = endpoint(board_client.view, function(handle, input)
    return handle:rename(input :: work.RenameViewRequest)
end, "view_id")

M.delete_view = endpoint(board_client.view, function(handle, input)
    return handle:delete(input :: { view_id: string })
end, "view_id")

M.update = endpoint(board_client.board, function(handle, input)
    return handle:update(input :: work.UpdateRequest)
end, "board_id")

M.list_packs = endpoint(board_client.board, function(handle, input)
    return handle:list_packs(input :: {})
end, nil, nil, add_create_access)

M.pack_plan = endpoint(board_client.board, function(handle, input)
    return handle:pack_plan(input :: work.PackRequest)
end, "board_id")

M.pack_apply = endpoint(board_client.board, function(handle, input)
    return handle:pack_apply(input :: work.PackRequest)
end, "board_id")

M.pack_fleet = endpoint(board_client.packs, function(handle, input)
    return handle:list(input :: { pack: string?, limit: integer?, after: integer? })
end, nil, pack_list)

M.list_stage_runs = endpoint(board_client.board, function(handle, input)
    return handle:list_stage_runs(input :: work.StageRunsRequest)
end, "board_id")

return M
