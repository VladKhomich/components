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
type PackRow = { board_id: string, pack: string, version: string, digest: string }
type IntervalRow = { field_id: string, start_seq: integer, value_key: string, started_at: string, ended_at: string? }
type ChangeRow = {
    seq: integer, n: integer, subject: string, kind: string, field_id: integer?, before: domain.Json, after: domain.Json, actor: string,
    source: string?, origin: domain.JsonObject?, at: string,
}
type RawEvent = { id: string?, trace_context: domain.TraceContext?, seq: unknown, type: string, body: unknown }
type FoldEvent = { id: string?, trace_context: domain.TraceContext?, seq: integer, type: string, body: domain.EventBody }
type FoldResult = { plugin_job: string?, last_seq: integer, reindex_job: string?, migration_job: string?, rebalance_job: string?, recompute_job: string? }
type StageCheckpoint = { item_id: string, visit: integer, attempt: integer, progress: unknown }
type FoldBatch = { per: integer, trace_context: domain.TraceContext?,
    checkpoints: { [string]: StageCheckpoint }?,
    intervals: { SqlParams }?, interval_ends: { SqlParams }?, interval_shifts: { SqlParams }?,
    interval_keys: { [string]: { [string]: boolean } }?,
    at: string?, times: { [integer]: string }?, cache: { [string]: domain.Item }, dirty: { [string]: boolean }, history: { SqlParams }, rows: integer,
    observed: { [string]: integer }?, affected: { [string]: integer }?, stamped: { [string]: integer }?, rank_end: string?, written: { [integer]: integer }, board_id: string, usage: { [integer]: integer },
}
type ProjectionRange = { from_seq: integer?, to_seq: integer? }
type ProjectionBody = { [string]: unknown }
type ProjectionInput = {
    thread_id: string?, range: ProjectionRange?, events: { RawEvent }?, projection: { body: ProjectionBody? }?,
}
type PathMove = { previous: string, path: string }
type SubtreeStats = { size: integer, depth: integer, move_id: string? }
type Transaction = sql.Transaction
type Executor = Database | Transaction
-- Column names an inserted column; expr wraps its placeholder (the "%s").
type Column = { name: string, expr: string? }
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
type TotalResult = { total: integer, estimated: boolean }
type RowResult = { rows: { domain.Row }, inspected: integer?, scan_cursor: domain.Cursor? }
-- Plan is the built page statement and its count.
type BoundedPlan = { scans: { sql.SelectBuilder }, scan: integer, dialect: string, sort_count: integer,
    statement: (sql.SelectBuilder, integer, integer) -> (string, { unknown }) }
type GroupSeek = (boolean, GroupKey?, string?, integer) -> (string, { unknown })
type Plan = { group_seek: GroupSeek?, bounded: BoundedPlan?, query: sql.SelectBuilder, tails: { sql.SelectBuilder },
    count: Count?, groups: integer, measures: { domain.MeasureColumn }?, take: integer }
type GroupKey = string | integer
type Database = sql.DB

type PredicateRender = { names: domain.GeneratedNames, dialect: string, board_id: string, alias: string?,
    visibility: domain.VisibilityCondition?, awaiting: ((string) -> (domain.Condition?, error?))? }

type ItemQuery = { scan: integer?, live_only: boolean?, groups: { string }?, measures: { domain.Measure }?,
    sorts: { domain.Sort }?, after: domain.Cursor?, count: integer? }

type Eligibility = { due: boolean, deadline_ms: integer? }

type Position = { board_after: string, inclusive: integer, board_scan: string, board_through: string?,
    discovery_turn: integer, pending_page_budget: integer }
type Checkpoint = { board_id: string, applied_seq: integer, after: string?, due_ms: integer? }
type VisibilityPosition = {seq: integer, item: string}
type Collection = {name: string, keys: string, where: string, order: string?, protection: string?, age: string?, before: string | integer | nil}
type CollectionPosition = {name: string, after: {unknown}}
type Pruned = { removed: integer, more: boolean, spent: integer?, examined: integer?, cursor: string? }
return { Position = Position, Checkpoint = Checkpoint, Collection = Collection, CollectionPosition = CollectionPosition,
    VisibilityPosition = VisibilityPosition, Pruned = Pruned,
    Eligibility = Eligibility,
    ItemQuery = ItemQuery, PredicateRender = PredicateRender,
    SqlParams = SqlParams, WorkingState = WorkingState, OperationPosition = OperationPosition, LinkRow = LinkRow,
    InboundLink = InboundLink, RebalanceState = RebalanceState,
    CommentPosition = CommentPosition, LinkPosition = LinkPosition, PackRow = PackRow, IntervalRow = IntervalRow, ChangeRow = ChangeRow,
    RawEvent = RawEvent, FoldEvent = FoldEvent, FoldResult = FoldResult, StageCheckpoint = StageCheckpoint,
    FoldBatch = FoldBatch, ProjectionRange = ProjectionRange, ProjectionBody = ProjectionBody,
    ProjectionInput = ProjectionInput, PathMove = PathMove, SubtreeStats = SubtreeStats,
    Executor = Executor, Column = Column,
    ProjectionOutput = ProjectionOutput, MetaInput = MetaInput, Published = Published, OwnedTable = OwnedTable,
    Cleanup = Cleanup, ReindexBatch = ReindexBatch, StageRun = StageRun, SubtreeMember = SubtreeMember, Seed = Seed,
    Count = Count, TotalResult = TotalResult, RowResult = RowResult, BoundedPlan = BoundedPlan,
    GroupSeek = GroupSeek, Plan = Plan, GroupKey = GroupKey, Database = Database, Transaction = Transaction,
}
