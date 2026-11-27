-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local codec = require("codec")
local sql = require("sql")
local storage = require("storage")
local types = require("types")

local M = {}

function M.approvals(db: storage.Executor, board_id: string, item_id: string, visit: integer): ({ types.Row }?, error?)
    return db:query([[SELECT actor,decision,at FROM kickside_work_approval
        WHERE board_id=$1 AND item_id=$2 AND visit=$3 ORDER BY at,actor]], { board_id, item_id, visit })
end

function M.stage_run(tx: storage.Executor, board_id: string, item_id: string, visit: integer, attempt: integer): (types.Row?, error?)
    local rows, err = tx:query("SELECT outcome FROM kickside_work_stage_run WHERE board_id = $1 AND item_id = $2 AND visit = $3 AND attempt = $4", { board_id, item_id, visit, attempt })
    if err or not rows then return nil, err end
    return rows[1], nil
end

function M.stage_runs(tx: storage.Executor, board_id: string, item_id: string, limit: integer, visit: integer?, attempt: integer?, visits: { integer }?): ({ types.Row }?, error?)
    local params: storage.SqlParams = { board_id, item_id }
    local where = "board_id = $1 AND item_id = $2"
    if visit and attempt then
        params[3], params[4] = visit, attempt
        where = where .. " AND (visit, attempt) < ($3, $4)"
    end
    if visits then
        local markers: { string } = {}
        for _, v in ipairs(visits) do
            params[#params + 1] = v
            markers[#markers + 1] = "$" .. #params
        end
        where = where .. " AND visit IN (" .. table.concat(markers, ",") .. ")"
    end
    params[#params + 1] = limit
    return tx:query("SELECT * FROM kickside_work_stage_run WHERE " .. where .. " ORDER BY visit DESC, attempt DESC LIMIT $" .. #params, params)
end

function M.start_run(tx: storage.Executor, board_id: string, item_id: string, body: types.EventBody): (boolean?, error?)
    local _, err = tx:execute([[INSERT INTO kickside_work_stage_run (board_id,item_id,visit,attempt,state,started)
        VALUES ($1,$2,$3,$4,$5,$6)]], { board_id, item_id, body.visit, body.attempt, body.state, body.at })
    if err then return nil, err end
    return true, nil
end

function M.report_run(tx: storage.Executor, board_id: string, item_id: string, body: types.EventBody, progress: unknown,
    trace: types.TraceContext?): (boolean?, error?)
    local _, err = tx:execute([[INSERT INTO kickside_work_stage_run (board_id,item_id,visit,attempt,state,started,finished,outcome,outputs,progress,flow_run)
        VALUES ($1,$2,$3,$4,$5,$6,$6,$7,$8,$9,$10)
        ON CONFLICT (board_id,item_id,visit,attempt) DO UPDATE SET finished=excluded.finished,outcome=excluded.outcome,
            outputs=excluded.outputs,progress=COALESCE(excluded.progress,kickside_work_stage_run.progress),flow_run=excluded.flow_run]],
        { board_id, item_id, body.visit, body.attempt, body.state, body.at, body.outcome,
            codec.encode(body.outputs), progress, trace and trace.run_id or sql.NULL })
    if err then return nil, err end
    return true, nil
end

function M.record_approval(tx: storage.Executor, board_id: string, item_id: string, body: types.EventBody): (boolean?, error?)
    local _, err = tx:execute([[INSERT INTO kickside_work_approval (board_id,item_id,visit,actor,decision,at)
        VALUES ($1,$2,$3,$4,$5,$6) ON CONFLICT (board_id,item_id,visit,actor) DO UPDATE SET decision = excluded.decision, at = excluded.at]],
        { board_id, item_id, body.visit, body.actor, body.decision, body.at })
    if err then return nil, err end
    return true, nil
end

function M.checkpoint_runs(tx: storage.Executor, board_id: string, rows: { storage.StageCheckpoint }, per: integer): (boolean?, error?)
    local size = math.min(per, 100)
    for first = 1, #rows, size do
        local params: storage_types.SqlParams = {}
        local tuples: { string } = {}
        for i = first, math.min(first + size - 1, #rows) do
            local row, n = rows[i], #params
            params[n + 1], params[n + 2], params[n + 3], params[n + 4] = row.item_id, row.visit, row.attempt, row.progress
            tuples[#tuples + 1] = string.format("(CAST($%d AS text), CAST($%d AS integer), CAST($%d AS integer), CAST($%d AS text))",
                n + 1, n + 2, n + 3, n + 4)
        end
        params[#params + 1] = board_id
        local _, err = tx:execute("WITH pending(item_id, visit, attempt, progress) AS (VALUES " .. table.concat(tuples, ", ") .. [[)
            UPDATE kickside_work_stage_run AS run SET progress = pending.progress FROM pending
            WHERE run.item_id = pending.item_id AND run.visit = pending.visit AND run.attempt = pending.attempt
                AND run.board_id = $]] .. #params, params)
        if err then return nil, err end
    end
    return true, nil
end

return M
