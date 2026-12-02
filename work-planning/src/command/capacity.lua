-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board = require("board")
local capacity = require("capacity")
local types = require("types")
local attachment_repo = require("attachment_repo")
local capacity_repo = require("capacity_repo")
local identity = require("identity")
local planning_db = require("planning_db")
local M = {}

type Request = { board_id: string, sprint_id: string, expected_version: integer, unit: types.CapacityUnit, rows: { types.CapacityRow } }
type Result = { version: integer, unit: types.CapacityUnit }
M.Request = Request
M.Result = Result

function M.set_capacity(request: Request): (Result?, error?)
    local invalid = capacity.check_rows(request.rows)
    if invalid then return nil, invalid end
    for _, row in ipairs(request.rows) do
        if row.person:find("\0", 1, true) or not identity.is_valid_id(row.person) then
            return nil, board.problem(errors.INVALID, "planning_capacity_person", "Capacity requires a canonical person ID.")
        end
    end

    local context, err = board.context(request.board_id)
    if not context then return nil, err end
    local sprint, read_err = board.sprint(request.board_id, request.sprint_id, context.as_of)
    if not sprint then return nil, read_err end
    if not context.access.write or not sprint.access.write then
        return nil, board.problem(errors.PERMISSION_DENIED, "planning_write_required", "Sprint capacity requires board WRITE.")
    end
    local schema, schema_err = board.schema(request.board_id, context.as_of)
    if not schema then return nil, schema_err end
    local attachment = context.attachment_id :: string
    local expected = request.expected_version
    return planning_db.with_tx(function(tx: planning_db.Transaction): (Result?, error?)
        local _, fence_err = attachment_repo.fence(tx, attachment, request.board_id)
        if fence_err then return nil, fence_err end
        local version, write_err = capacity_repo.upsert_header(tx, {
            attachment_id = attachment, board_id = request.board_id, sprint_id = request.sprint_id,
            unit = request.unit, version = expected + 1,
        }, expected)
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
