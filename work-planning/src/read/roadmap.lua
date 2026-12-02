-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board = require("board")
local mapping = require("mapping")
local types = require("types")
local work = require("work")

local function roadmap(request: { board_id: string }): ({ types: { [string]: mapping.RoadmapType } }?, error?)
    local context, err = board.context(request.board_id)
    if not context then return nil, err end
    local schema, schema_err = board.schema(request.board_id, context.as_of)
    if not schema then return nil, schema_err end
    local fields, map_err = mapping.roadmap(schema.compiled :: work.Compiled, (context.config or {}) :: types.Config)
    if not fields then return nil, map_err end
    return { types = fields }, nil
end

return { roadmap = roadmap }
