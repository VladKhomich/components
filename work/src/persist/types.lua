-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local domain = require("domain")

-- SQL parameter lists and result rows; rows are narrowed field by field.
type SqlParams = { unknown }
-- Finding names why an op or a transition is refused: a stable code, the message and the field it concerns.
type WorkingState = { items: { [string]: domain.Item }, links: { [string]: boolean } }
type OperationPosition = {at: string, id: string}
type LinkRow = { from_id: string, type: string, to_board_id: string, to_id: string, at: string, seq: integer }
type InboundLink = { board_id: string, from_id: string, type: string, at: string, seq: integer }
type RebalanceState = { offset: integer, total: integer, direction: string }
type CommentPosition = { created_at: string, comment_id: string }
type LinkPosition = { seq: integer, board_id: string, from_id: string, type: string, to_board_id: string, to_id: string }
type IntervalRow = { field_id: string, start_seq: integer, value_key: string, started_at: string, ended_at: string? }
type ChangeRow = {
    seq: integer, n: integer, subject: string, kind: string, field_id: integer?, before: domain.Json, after: domain.Json, actor: string,
    source: string?, origin: domain.JsonObject?, at: string,
}
type RawEvent = { id: string?, trace_context: domain.TraceContext?, seq: unknown, type: string, body: unknown }
type FoldEvent = { id: string?, trace_context: domain.TraceContext?, seq: integer, type: string, body: domain.EventBody }
type FoldResult = { plugin_job: string?, last_seq: integer, reindex_job: string?, migration_job: string?, rebalance_job: string?, recompute_job: string? }
type StageCheckpoint = { item_id: string, visit: integer, attempt: integer, progress: unknown }
type FoldBatch = { trace_context: domain.TraceContext?,
    checkpoints: { [string]: StageCheckpoint }?,
    intervals: { SqlParams }?, interval_ends: { SqlParams }?, at: string?, times: { [integer]: string }?, cache: { [string]: domain.Item }, dirty: { [string]: boolean }, history: { SqlParams }, rows: integer,
    observed: { [string]: integer }?, affected: { [string]: integer }?, rank_end: string?, written: { [integer]: integer }, board_id: string, usage: { [integer]: integer },
}
type ProjectionRange = { from_seq: integer?, to_seq: integer? }
type ProjectionBody = { [string]: unknown }
type ProjectionInput = {
    thread_id: string?, range: ProjectionRange?, events: { RawEvent }?, projection: { body: ProjectionBody? }?,
}
type Write = {
    group: string, thread_id: string?, events: { domain.Event }, ops: { integer }, expect_subject: string?, expect_version: integer?, expect_head: integer?,
    expect_schema_version: integer?, guards: { [string]: integer }?, caller_expect: boolean,
}
type PathMove = { previous: string, path: string }
type SubtreeStats = { size: integer, depth: integer }
type Executor = Database | sql.Transaction
type OperationRow = { deadline: domain.Deadline?, board_id: string, operation_id: string, kind: string, request_hash: string,
    actor_id: string, actor_context: string, data: domain.Row, status: string, processed: integer, counts: { [string]: integer }, error_code: string?, job_id: string }
-- Column names an inserted column; expr wraps its placeholder (the "%s").
type Column = { name: string, expr: string? }
type Finder = { find: (self: Finder, request: { [string]: unknown }) -> (unknown, error?) }
type ProjectionOutput = { body: unknown, last_seq: integer }
type MetaInput = { thread_id: string? }
type Published = { published: boolean }
type OwnedTable = { name: string, keys: string, order: string? }
type Cleanup = { success: boolean, needs_continue: boolean, deleted: integer }
type ReindexBatch = { done: boolean, completed: boolean? }
type StageRun = { item_id: string, state: string, visit: integer, attempt: integer, started: string, finished: string?, outcome: string? }
type SubtreeMember = { item_id: string, parent_id: string? }
type Seed = { id: string, seq: integer, event_no: integer }
-- Count counts the matches up to cap + 1, before any page or cursor applies.
type Count = { statement: string, args: { unknown }, cap: integer, beyond: string?, beyond_args: { unknown }? }
type RowResult = { rows: { domain.Row }, inspected: integer?, scan_cursor: domain.Cursor? }
-- Plan is the built page statement and its count.
type BoundedPlan = { scans: { sql.SelectBuilder }, scan: integer, dialect: string, order: { domain.Sort },
    statement: (sql.SelectBuilder, integer, integer) -> (string, { unknown }) }
type MeasureColumn = { id: string, scale: integer, decimal_key: boolean }
type GroupSeek = (boolean, GroupKey?, string?, integer) -> (string, { unknown })
type Plan = { group_seek: GroupSeek?, bounded: BoundedPlan?, query: sql.SelectBuilder, tails: { sql.SelectBuilder },
    count: Count?, groups: integer, measures: { MeasureColumn }?, take: integer }
type GroupKey = string | integer
type Database = sql.DB

type ItemQuery = { scan: integer?, live_only: boolean?, groups: { string }?, measures: { domain.Measure }?, sorts: { domain.Sort }?, where: domain.Where?, after: domain.Cursor?, count: integer?, peer_visibility: domain.VisibilityCondition? }

return {
    ItemQuery = ItemQuery,
    SqlParams = SqlParams, WorkingState = WorkingState, OperationPosition = OperationPosition, LinkRow = LinkRow,
    InboundLink = InboundLink, RebalanceState = RebalanceState,
    CommentPosition = CommentPosition, LinkPosition = LinkPosition, IntervalRow = IntervalRow, ChangeRow = ChangeRow,
    RawEvent = RawEvent, FoldEvent = FoldEvent, FoldResult = FoldResult, StageCheckpoint = StageCheckpoint,
    FoldBatch = FoldBatch, ProjectionRange = ProjectionRange, ProjectionBody = ProjectionBody,
    ProjectionInput = ProjectionInput, Write = Write, PathMove = PathMove, SubtreeStats = SubtreeStats,
    Executor = Executor, OperationRow = OperationRow, Column = Column, Finder = Finder,
    ProjectionOutput = ProjectionOutput, MetaInput = MetaInput, Published = Published, OwnedTable = OwnedTable,
    Cleanup = Cleanup, ReindexBatch = ReindexBatch, StageRun = StageRun, SubtreeMember = SubtreeMember, Seed = Seed,
    Count = Count, RowResult = RowResult, BoundedPlan = BoundedPlan, MeasureColumn = MeasureColumn,
    GroupSeek = GroupSeek, Plan = Plan, GroupKey = GroupKey, Database = Database,
}
