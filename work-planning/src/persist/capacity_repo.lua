-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local planning_db = require("planning_db")
local capacity = require("capacity")
local types = require("types")
local work = require("work")
local M = {}

type Header = { attachment_id: string, board_id: string, sprint_id: string, unit: types.CapacityUnit, version: integer }

function M.get(ex: planning_db.Executor, attachment: string, sprint: string): (types.Capacity?, error?)
    local rows, err = ex:query([[
        SELECT s.unit, s.version, c.person, c.amount
        FROM kickside_work_planning_capacity_sprint s
        LEFT JOIN kickside_work_planning_capacity c ON c.attachment_id = s.attachment_id AND c.sprint_id = s.sprint_id
        WHERE s.attachment_id = $1 AND s.sprint_id = $2
        ORDER BY c.person LIMIT $3
    ]], { attachment, sprint, capacity.MAX_PEOPLE + 1 })
    if err then return nil, err end
    local result: types.Capacity = { rows = {} }
    if #(rows or {}) > capacity.MAX_PEOPLE then
        return nil, errors.new({ kind = errors.INTERNAL, message = "Stored sprint capacity exceeds its person limit.",
            details = { code = "planning_capacity_row_limit" } })
    end
    for _, row in ipairs(rows or {}) do
        result.unit, result.version = row.unit :: types.CapacityUnit, math.tointeger(tonumber(row.version))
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

function M.upsert_header(tx: planning_db.Transaction, header: Header, expected: integer): (integer?, error?)
    local rows, err
    if expected == 0 then
        rows, err = tx:query([[
            INSERT INTO kickside_work_planning_capacity_sprint (attachment_id, board_id, sprint_id, unit, version)
            VALUES ($1, $2, $3, $4, $5)
            ON CONFLICT (attachment_id, sprint_id) DO NOTHING RETURNING version
        ]], { header.attachment_id, header.board_id, header.sprint_id, header.unit, header.version })
    else
        rows, err = tx:query([[
            UPDATE kickside_work_planning_capacity_sprint SET unit = $3, version = $4
            WHERE attachment_id = $1 AND sprint_id = $2 AND version = $5 RETURNING version
        ]], { header.attachment_id, header.sprint_id, header.unit, header.version, expected })
    end
    if err then return nil, err end
    return rows and rows[1] and header.version or nil, nil
end

function M.replace_rows(tx: planning_db.Transaction, attachment: string, sprint: string, rows: { types.CapacityRow }): (boolean?, error?)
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

function M.retire_sprints(tx: planning_db.Transaction, attachment: string, sprints: { string }): (boolean?, error?)
    if #sprints == 0 then return true, nil end
    local params: work.SqlParams = { attachment }
    local marks: { string } = {}
    for i, sprint in ipairs(sprints) do
        params[i + 1], marks[i] = sprint, "$" .. (i + 1)
    end
    local _, delete_err = tx:execute("DELETE FROM kickside_work_planning_capacity_sprint WHERE attachment_id = $1 AND sprint_id IN ("
        .. table.concat(marks, ", ") .. ")", params)
    if delete_err then return nil, delete_err end
    return true, nil
end

function M.delete_page(tx: planning_db.Transaction, attachment: string, limit: integer): (boolean?, error?)
    local sprints, err = M.page_sprints(tx, attachment, "", limit)
    if not sprints then return nil, err end
    local _, delete_err = M.retire_sprints(tx, attachment, sprints)
    if delete_err then return nil, delete_err end
    return #sprints == limit, nil
end

return M
