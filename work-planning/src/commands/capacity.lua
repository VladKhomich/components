-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board = require("board")
local capacity_repo = require("capacity_repo")
local identity = require("identity")
local planning_db = require("planning_db")
local M = {}

type Request = { board_id: string, sprint_id: string, expected_version: integer, unit: capacity_repo.Unit, rows: { capacity_repo.Row } }
type Result = { version: integer, unit: capacity_repo.Unit }
M.Request = Request
M.Result = Result

function M.set_capacity(request: Request): (Result?, error?)
    local seen: { [string]: boolean } = {}
    for _, row in ipairs(request.rows) do
        if row.person:find("\0", 1, true) or not identity.is_valid_id(row.person) then
            return nil, board.problem(errors.INVALID, "planning_capacity_person", "Capacity requires a canonical person ID.")
        end
        if seen[row.person] then
            return nil, board.problem(errors.INVALID, "planning_capacity_duplicate_person", "Set one capacity amount per person.")
        end
        seen[row.person] = true
    end

    local schema, plugin, err = board.active(request.board_id)
    if not schema or not plugin then return nil, err end
    local sprint, read_err = board.sprint(request.board_id, request.sprint_id, schema.as_of :: integer)
    if not sprint then return nil, read_err end
    if not sprint.access.write then
        return nil, board.problem(errors.PERMISSION_DENIED, "planning_write_required", "Sprint capacity requires board WRITE.")
    end
    local attachment = plugin.attachment_id :: string
    local expected = request.expected_version
    return planning_db.with_tx(function(tx: planning_db.Transaction, dialect: string): (Result?, error?)
        local version, write_err = capacity_repo.upsert_header(tx, {
            attachment_id = attachment, board_id = request.board_id, sprint_id = request.sprint_id,
            unit = request.unit, version = expected + 1,
        }, expected, schema.as_of :: integer, dialect)
        if write_err then return nil, write_err end
        if not version then
            return nil, board.problem(errors.CONFLICT, "planning_capacity_version_conflict",
                "Sprint capacity changed. Read its current version and try again.")
        end
        local _, replace_err = capacity_repo.replace_rows(tx, attachment, request.sprint_id, request.rows)
        if replace_err then return nil, replace_err end
        return { version = version, unit = request.unit }, nil
    end)
end

return M
