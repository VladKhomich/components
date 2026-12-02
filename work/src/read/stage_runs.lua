-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local storage_types = require("storage_types")
local access = require("access")
local budget = require("budget")
local item_view = require("item_view")
local process_repo = require("process_repo")
local codec = require("codec")
local domain = require("domain")
local types = require("types")
local consts = require("consts")
local M = {}

function M.page(tx: storage_types.Executor, board: domain.Board, item: domain.Item, limit: integer, after: string?, current: boolean?): (domain.StageRunsResult?, error?)
    local visit: integer?, attempt: integer?
    if after then
        local v, a = after:match("^(%d+):(%d+)$")
        if v and a then visit, attempt = math.tointeger(tonumber(v)), math.tointeger(tonumber(a)) end
        if not visit or not attempt or visit < 1 or attempt < 1 then
            return nil, errors.new({ kind = errors.INVALID, message = "after is a stage-run cursor", details = { code = "stage_runs_cursor_invalid" } })
        end
    end
    local visits: { integer }? = nil
    if current then
        visits = { item.visit }
        for _, data in pairs(item.work and item.work.region_data or {}) do visits[#visits + 1] = data.visit :: integer end
    end
    local rows, err = process_repo.stage_runs(tx, board.board_id, item.item_id, limit + 1, visit, attempt, visits)
    if err or not rows then return nil, err end
    local runs: { domain.StageRun } = {}
    for i = 1, math.min(#rows, limit) do
        local row = rows[i]
        local visit, err = codec.need_int(row, "visit")
        if err or not visit then return nil, err end
        local attempt, err = codec.need_int(row, "attempt")
        if err or not attempt then return nil, err end
        local state, err = codec.need(row, "state")
        if err or not state then return nil, err end
        local started, err = codec.need(row, "started")
        if err or not started then return nil, err end
        local outputs, err = codec.stored(row.outputs, nil)
        if err then return nil, err end
        local progress, err = codec.stored(row.progress, nil)
        if err then return nil, err end
        local retry_at: string? = nil
        local function scheduled(data: domain.ProcessData?): string?
            if not data or (data.visit or item.visit)~=visit or data.attempt~=attempt then return nil end
            return data.timer_due and data.timer_due[consts.RETRY_TIMER_PREFIX .. (attempt+1)]
        end
        retry_at=scheduled(item.work)
        for _,data in pairs(item.work and item.work.region_data or {}) do
            local due=scheduled(data)
            if due then retry_at=due end
        end
        runs[i] = { retry_at=retry_at, visit = visit, attempt = attempt, state = state, started_at = started, finished_at = codec.text(row.finished),
            outcome = codec.text(row.outcome), flow_run = codec.text(row.flow_run), outputs = outputs :: domain.JsonObject?, progress = progress :: domain.JsonObject? }
    end
    local last = runs[#runs]
    return { stage_runs = runs, after = #rows > limit and (last.visit .. ":" .. last.attempt) or nil }, nil
end

function M.list(request: domain.StageRunsRequest): (domain.StageRunsResult?, error?)
    return budget.run(request, function(context: types.ReadContext): (domain.StageRunsResult?, error?)
        return access.with_snapshot(request.board_id, request.min_seq, function(tx: storage_types.Executor, board: domain.Board, _dialect: string): (domain.StageRunsResult?, error?)
            local item, err = item_view.find(tx, board, request.item)
            if err then return nil, err end
            if not item then return nil, errors.new({ kind = errors.NOT_FOUND, message = "item not found", details = { code = "item_not_found" } }) end
            return M.page(tx, board, item, request.limit or 50, request.after)
        end, context)
    end)
end
return M
