-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local types = require("types")
local domain_types = require("domain_types")

-- A database handle or an open transaction; statements run on either.
type Transaction = sql.Transaction
type Database = sql.DB
type Executor = Database | Transaction

-- SQL parameter lists and result rows; rows are narrowed field by field.
type SqlParams = { unknown }
type Row = { [string]: unknown }

type ItemRow = domain_types.ItemRow
type Names = { base: string, item: string, set: string, fts: string }
-- System columns every generated item row keeps (kind text or int).
type SystemColumn = { name: string, kind: string }
-- Table is one catalog's generated table set at a layout.
type Table = { names: Names, layout: types.Layout }

-- TermRefRow locates one term reference inside a product's document.
type TermRefRow = { product_id: string, attribute_id: integer, ctx: string, path: string }
-- Condition is a clause over alias i (generated row) and r (product row).
type Condition = { sql: string, args: { unknown } }

type Dropped = { rows: integer, more: boolean }
type Due = {ids: {string}, head: integer?}
type Column = { name: string, expr: string? }
type FoldResult = { rebuild_job: string?, jobs: { string }, last_seq: integer }
type FoldReceipt = { seq: integer, at: string, receipt: types.Receipt }
type GenerationUpdate = {
    generation: integer, compiled: string, digest: string, layout_digest: string, at: string,
}
type CatalogInsert = GenerationUpdate & { catalog_id: string, item_table: string, seq: integer }
type GenerationRow = {
    catalog_id: string, generation: integer, declaration: types.Declaration, compiled: string,
    digest: string, class: string, actor: string, seq: integer, at: string,
}
type Generation = { declaration: types.Declaration, compiled: types.Compiled }
type Reservation = { component_id: string, token: string }
type Touched = { derived: { [string]: boolean }, cache: { [string]: types.Product } }
type Driver = {
    applied: integer, budget: integer, accepts: { [string]: string },
    rows: () -> integer, pending: (() -> boolean)?, apply: (types.FoldStep, integer) -> error?,
}
type Batch = {
    cache: { [string]: types.Product }, ids: types.IdSet, rows: integer, derived: types.IdSet, usage: domain_types.Usage,
    products: integer, items: integer, trashed: integer,
    product_writes: { [string]: types.Product }, product_inserts: boolean, checks_work: boolean,
    prefetched: { [string]: types.Product }, prefetched_through: integer,
}
type Entry = {
    seq: integer, n: integer, subject: string, kind: string, attribute_id: integer?, ctx: string?, before: types.Json, after: types.Json,
    actor: string, source: string?, origin: types.Json, at: string,
}
type Page = { subject: string?, before: string?, limit: integer }
type PageResult = { rows: { Entry }, next_cursor: string? }
type MapRow = { old_id: string, new_id: string, refs: { types.ExportedValue } }
type Statement = { statement: string, args: SqlParams }
type Count = Statement & { cap: integer }
type Range = { condition: Condition?, direction: string? }
type Plan = {
    sort_column: string?, count: Count?, after: types.Cursor?, scan: integer?,
    ranges: (types.Cursor?) -> { Range }, page: (Range, integer?, integer) -> Statement,
}
type Candidates = { kind: "ids", ids: { string } }
type ItemFilter = { family: string?, status: string?, root_id: string?, parent_id: string? }
type Tombstone = { product_id: string, updated_seq: integer }
type Position = domain_types.SweepPosition
type Cleanup = { catalog_id: string, cleaned: integer }
type Key = string|integer
type Cursor = { at:string, keys:{ Key }}
type ArchivePage = { removed: integer, spent: integer, cursor: Cursor? }
type CleanupTable = { name: string, keys: string }
type DeletePage = { removed: integer, more: boolean }
type TeardownPage = { done: boolean, removed: integer }
type DueCursor = { seq: integer, product_id: string }
type ReleaseProduct = { product_id: string, version: integer }
type Output = { body: unknown, last_seq: integer }
type Stored = { receipt: types.Receipt, first_seq: integer }
type Reference = { request_id: string, job_id: string? }
type Task = { request_id: string, model_id: string, root: integer, identity: types.JsonObject, channels: { string }?,
    trace_context: types.TraceContext?, job_id: string, after_product: string, batch: types.ReleaseRequest?, done: integer }
type Publication = { channel: string, release_id: string?, state: string, seq: integer }
type Withdrawn = { rows: integer, more: boolean }
type Result = { rows: integer, more: boolean }
type Term = { vocabulary: string, code: string, parent: string?, retired: integer, labels: { [string]: string } }
type Fragment = Condition & { equality_column: string? }
type Environment = { reader: types.Reader, set_table: string, position: string, resolve: types.Resolver }
type Compilation = { reader: types.Reader, set_table: string, position: string, resolve: types.Resolver, leaves: integer, values: integer }

return {
    Dropped = Dropped,
    Due = Due,
    Column = Column,
    FoldResult = FoldResult,
    FoldReceipt = FoldReceipt,
    GenerationUpdate = GenerationUpdate,
    CatalogInsert = CatalogInsert,
    GenerationRow = GenerationRow,
    Generation = Generation,
    Reservation = Reservation,
    Touched = Touched,
    Driver = Driver,
    Batch = Batch,
    Entry = Entry,
    Page = Page,
    PageResult = PageResult,
    MapRow = MapRow,
    Statement = Statement,
    Count = Count,
    Range = Range,
    Plan = Plan,
    Candidates = Candidates,
    ItemFilter = ItemFilter,
    Tombstone = Tombstone,
    Position = Position,
    Cleanup = Cleanup,
    Key = Key,
    Cursor = Cursor,
    ArchivePage = ArchivePage,
    CleanupTable = CleanupTable,
    DeletePage = DeletePage,
    TeardownPage = TeardownPage,
    DueCursor = DueCursor,
    ReleaseProduct = ReleaseProduct,
    Output = Output,
    Stored = Stored,
    Reference = Reference,
    Task = Task,
    Publication = Publication,
    Withdrawn = Withdrawn,
    Result = Result,
    Term = Term,
    Fragment = Fragment,
    Environment = Environment,
    Compilation = Compilation,
    Database = Database,
    Executor = Executor,
    Transaction = Transaction,
    SqlParams = SqlParams,
    Row = Row,
    ItemRow = ItemRow,
    Names = Names,
    SystemColumn = SystemColumn,
    Table = Table,
    TermRefRow = TermRefRow,
    Condition = Condition,
}
