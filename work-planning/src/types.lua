-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local work = require("work")

type Member = { item_id: string, version: integer }
type CapacityUnit = "minutes" | "points"
type CapacityRow = { person: string, amount: number }
type Capacity = { unit: CapacityUnit?, version: integer?, rows: { CapacityRow } }
type Bucket = { load: number, missing_estimates: integer, items: integer, capacity: number? }
type Person = Bucket & { person: string }
type CapacityReport = {
    unit: CapacityUnit?, version: integer?, rows: { Person }, total: Bucket, unassigned: Bucket,
    estimates_available: boolean, caller_visible: boolean, incomplete: boolean, as_of: integer,
}

type PreviewRequest = { board_id: string, sprint_id: string, rollover_id: string? }
type Snapshot = PreviewRequest & { head: integer, generation: integer, sprint_version: integer, members: { Member } }
type Preview = { snapshot: Snapshot, token: string }
type CloseRequest = Preview & { key: string }
type Config = {
    issue_types: { string }?, epic_types: { string }?, epic_due_field: string?, points_field: string?,
}
type SchemaRequest = { config: Config }
type FragmentType = { id: string, fields: { string }, title: string?, process: string? }
type Fragment = { fields: { work.FieldDecl }, item_types: { FragmentType }, processes: { work.ProcessDecl } }
type SchemaResult = { fragment: Fragment }
type EstimateFields = { original: string, remaining: string }

type PlanningClient = {
    plan_sprint: (PlanningClient, unknown) -> (unknown, error?),
    move_dates: (PlanningClient, unknown) -> (unknown, error?),
    check_capacity: (PlanningClient, unknown) -> (unknown, error?),
    set_capacity: (PlanningClient, unknown) -> (unknown, error?),
    workload: (PlanningClient, unknown) -> (CapacityReport?, error?),
    roadmap: (PlanningClient, unknown) -> (unknown, error?),
}
type SprintsClient = {
    plan_close: (SprintsClient, unknown) -> (Preview?, error?),
    close: (SprintsClient, unknown) -> (work.ApplyResult?, error?),
}

return { PlanningClient = PlanningClient, SprintsClient = SprintsClient,
    Member = Member, PreviewRequest = PreviewRequest, Snapshot = Snapshot, Preview = Preview, CloseRequest = CloseRequest,
    Config = Config, SchemaRequest = SchemaRequest, FragmentType = FragmentType, Fragment = Fragment, SchemaResult = SchemaResult,
    EstimateFields = EstimateFields, CapacityUnit = CapacityUnit, CapacityRow = CapacityRow, Capacity = Capacity,
    Bucket = Bucket, Person = Person, CapacityReport = CapacityReport,
}
