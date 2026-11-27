-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local domain = require("domain")

type Map = domain.JsonObject
type Input = { board_id: string, item: string, state: string, cursor: domain.ChangesCursor? }
type Config = { timeout_ms: integer? }
type Match = { id: string, state: string, version: integer }
type Result = { status: string, cursor: domain.ChangesCursor, item: Match? }
type Observation = domain.ReadStamp & { cursor: domain.ChangesCursor, item: Match? }
type Context = {
    input: Input,
    budget: domain.ReadBudget,
    deadline: domain.Deadline,
    cursor: domain.ChangesCursor?,
}
type ProjectionCursor = { id: string, status: string }

return {}
