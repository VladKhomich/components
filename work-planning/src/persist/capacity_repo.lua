-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local planning_db = require("planning_db")
local sql = require("sql")
local work = require("work")
local M = {}

local PLUGIN = "kickside.work.planning:plugin"
M.MAX_PEOPLE = 200

type Unit = "minutes" | "points"
type Row = { person: string, amount: number }
type Capacity = { unit: Unit?, version: integer?, rows: { Row } }
type Header = { attachment_id: string, board_id: string, sprint_id: string, unit: Unit, version: integer }
M.Unit = Unit
M.Row = Row
M.Capacity = Capacity

-- Call only after Work has admitted the sprint to the current reader.
function M.get(ex: planning_db.Executor, board_id: string, attachment: string, sprint: string, as_of: integer): (Capacity?, error?)
    -- Seek one candidate per key before checking identity and lifecycle.
    local rows, err = ex:query([[
        WITH sprint AS (
            SELECT board_id, item_id, type, life FROM kickside_work_item
            WHERE (board_id, item_id) >= ($1, $2) ORDER BY board_id, item_id LIMIT 1
        ), planning AS (
            SELECT board_id, plugin, attachment_id, active FROM kickside_work_plugin
            WHERE (board_id, plugin) >= ($1, $3) ORDER BY board_id, plugin LIMIT 1
        )
        SELECT s.unit, s.version, c.person, c.amount
        FROM sprint i
        JOIN kickside_work_board b ON b.board_id = $1
        JOIN planning p ON p.board_id = b.board_id AND p.plugin = $3 AND p.attachment_id = $4 AND p.active = 1
        LEFT JOIN kickside_work_planning_capacity_sprint s ON s.attachment_id = $4 AND s.sprint_id = $2 AND s.board_id = $1
        LEFT JOIN kickside_work_planning_capacity c ON c.attachment_id = s.attachment_id AND c.sprint_id = s.sprint_id
        WHERE i.board_id = b.board_id AND i.item_id = $2 AND i.type = 'sprint' AND i.life = 'live' AND b.applied_seq = $5
        ORDER BY c.person LIMIT $6
    ]], { board_id, sprint, PLUGIN, attachment, as_of, M.MAX_PEOPLE + 1 })
    if err then return nil, err end
    if #(rows or {}) == 0 then
        return nil, errors.new({ kind = errors.CONFLICT, message = "The board changed during the Planning read.",
            details = { code = "planning_snapshot_stale" } })
    end
    local result: Capacity = { rows = {} }
    if #(rows or {}) > M.MAX_PEOPLE then
        return nil, errors.new({ kind = errors.INTERNAL, message = "Stored sprint capacity exceeds its person limit.",
            details = { code = "planning_capacity_row_limit" } })
    end
    for _, row in ipairs(rows or {}) do
        result.unit, result.version = row.unit :: Unit, math.tointeger(tonumber(row.version))
        if type(row.person) == "string" then
            local amount = tonumber(row.amount)
            if not amount then
                return nil, errors.new({ kind = errors.INTERNAL, message = "Stored capacity amount is invalid.",
                    details = { code = "planning_capacity_amount_invalid" } })
            end
            result.rows[#result.rows + 1] = { person = row.person, amount = amount }
        end
    end
    return result, nil
end

-- Seek one candidate on each primary key before checking its exact identity.
local UPSERT = [[
    INSERT INTO kickside_work_planning_capacity_sprint (attachment_id, board_id, sprint_id, unit, version)
    SELECT $1, $2, i.item_id, $3, $4
    FROM (
        SELECT board_id, item_id, type, life FROM kickside_work_item
        WHERE (board_id, item_id) >= ($2, $5) ORDER BY board_id, item_id LIMIT 1%s
    ) i
    JOIN (
        SELECT board_id, plugin, attachment_id, active FROM kickside_work_plugin
        WHERE (board_id, plugin) >= ($2, $6) ORDER BY board_id, plugin LIMIT 1%s
    ) p ON p.board_id = i.board_id AND p.plugin = $6 AND p.attachment_id = $1 AND p.active = 1
    JOIN kickside_work_board b ON b.board_id = i.board_id
    WHERE i.board_id = $2 AND i.item_id = $5 AND i.type = 'sprint' AND i.life = 'live'
      AND b.applied_seq = $7
      AND ($8 = 0 OR EXISTS (SELECT 1 FROM kickside_work_planning_capacity_sprint
          WHERE attachment_id = $1 AND sprint_id = $5))
    ON CONFLICT (attachment_id, sprint_id) DO UPDATE SET unit = excluded.unit, version = excluded.version
    WHERE kickside_work_planning_capacity_sprint.version = $8
    RETURNING version
]]

function M.upsert_header(tx: planning_db.Transaction, header: Header, expected: integer, as_of: integer,
    dialect: string): (integer?, error?)
    -- PostgreSQL holds admission through the capacity replacement.
    local lock = dialect == sql.type.POSTGRES and " FOR SHARE" or ""
    local rows, err = tx:query(UPSERT:format(lock, lock),
        { header.attachment_id, header.board_id, header.unit, header.version, header.sprint_id, PLUGIN, as_of, expected })
    if err then return nil, err end
    return rows and rows[1] and header.version or nil, nil
end

function M.replace_rows(tx: planning_db.Transaction, attachment: string, sprint: string, rows: { Row }): (boolean?, error?)
    local _, err = tx:execute(
        "DELETE FROM kickside_work_planning_capacity WHERE attachment_id = $1 AND sprint_id = $2", { attachment, sprint })
    if err then return nil, err end
    if #rows == 0 then return true, nil end

    local params: work.SqlParams = { attachment, sprint }
    local tuples: { string } = {}
    for i, row in ipairs(rows) do
        local n = #params
        tuples[i] = ("($1, $2, $%d, $%d)"):format(n + 1, n + 2)
        params[n + 1], params[n + 2] = row.person, row.amount
    end
    local _, insert_err = tx:execute("INSERT INTO kickside_work_planning_capacity (attachment_id, sprint_id, person, amount) VALUES "
        .. table.concat(tuples, ", "), params)
    if insert_err then return nil, insert_err end
    return true, nil
end

function M.retire_sprint(tx: planning_db.Transaction, board_id: string, attachment: string, sprint: string): (boolean?, error?)
    local _, err = tx:execute([[
        DELETE FROM kickside_work_planning_capacity_sprint
        WHERE attachment_id = $1 AND sprint_id = $2 AND board_id = $3
          AND NOT EXISTS (
              SELECT 1 FROM (
                  SELECT board_id, item_id, life FROM kickside_work_item
                  WHERE (board_id, item_id) >= ($3, $2) ORDER BY board_id, item_id LIMIT 1
              ) i WHERE i.board_id = $3 AND i.item_id = $2 AND i.life IN ('live', 'trashed')
          )
    ]], { attachment, sprint, board_id })
    if err then return nil, err end
    return true, nil
end

function M.page_sprints(ex: planning_db.Executor, attachment: string, after: string, limit: integer): ({ string }?, error?)
    local rows, err = ex:query([[
        SELECT sprint_id FROM kickside_work_planning_capacity_sprint
        WHERE attachment_id = $1 AND sprint_id > $2 ORDER BY sprint_id LIMIT $3
    ]], { attachment, after, limit })
    if err then return nil, err end
    local sprints: { string } = {}
    for i, row in ipairs(rows or {}) do sprints[i] = row.sprint_id :: string end
    return sprints, nil
end

function M.delete_page(tx: planning_db.Transaction, attachment: string, limit: integer): (boolean?, error?)
    local sprints, err = M.page_sprints(tx, attachment, "", limit)
    if not sprints then return nil, err end
    if #sprints == 0 then return false, nil end
    local params: work.SqlParams = { attachment }
    local marks: { string } = {}
    for i, sprint in ipairs(sprints) do
        params[i + 1], marks[i] = sprint, "$" .. (i + 1)
    end
    local _, delete_err = tx:execute("DELETE FROM kickside_work_planning_capacity_sprint WHERE attachment_id = $1 AND sprint_id IN ("
        .. table.concat(marks, ", ") .. ")", params)
    if delete_err then return nil, delete_err end
    return #sprints == limit, nil
end

return M
