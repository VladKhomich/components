-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local persist_types = require("persist_types")
local types = require("types")

type Built = { patch: { types.PatchStep }, document: types.Document, unique: { [string]: types.Value }, released: { string } }
type PendingTerm = { merged_into: string?, labels: { [string]: string }, parent: string?, retired: boolean }
type State = {
    db: persist_types.Executor, catalog: types.CatalogState, compiled: types.Compiled, catalog_id: string, actor: string,
    source: types.Source?, deadline_ns: integer, products: { [string]: types.Product }, skus: { [string]: string },
    freed: { [string]: boolean }, gone: { [string]: boolean }, uniques: { [string]: string }, released: { [string]: boolean }, axes: { [string]: string },
    vacated: { [string]: boolean }, stored_skus: { [string]: boolean }, siblings: { [string]: { [string]: string } },
        terms: { [string]: PendingTerm }, counted: { [string]: integer }, descendant_delta: { [string]: integer }, origin: types.Origin?, provenance: types.JsonObject?, proposal_id: string?,
        import: boolean, proposal: boolean,
    audit: boolean, stored_terms: { [string]: PendingTerm | false },
    -- items are the command's items; links holds, per link kind the command
    -- names, the ids its owner resolved, filled on first use so each kind is
    -- asked once per command.
    items: { types.ApplyItem }, links: { [string]: { [string]: boolean } }, assets: { [string]: types.LinkTarget }?,
    -- refined holds, per attribute id and canonical requested value, what the
    -- attribute type's functions made of it, for every value the command sets.
    refined: { [integer]: { [string]: types.Refined } },
}
type Prepared = { generation: integer?, refined: { [integer]: { [string]: types.Refined } }, links: { [string]: { [string]: boolean } } }
type PlanResult = { outcomes: { types.Outcome }, events: { types.Event }, ok: boolean }
type Thread = { id: string, kind: string, source: string }
type Attempt = { result: types.JsonObject, events: { types.Event }, expect: types.ThreadExpect?,
    as_of: integer, catalog_seq: integer, receipt_after_fold: boolean? }
type PipelineBuild = (integer, types.Deadline) -> (Attempt?, error?)
type Command = Callbacks & {
    client: types.ThreadsClient, thread: Thread, actor: string, deadline_ms: integer, deadline: types.Deadline?, fingerprint: unknown,
    idempotency: types.Idempotency?, trace_context: types.TraceContext?, build: PipelineBuild,
}
type Revisions = { [string]: integer }
type Rebuild = (string, string, integer, boolean, Revisions?) -> (types.CommandResult?, error?)
type Key = { marker: string, request_hash: string }
type Read = (string) -> (types.Receipt?, integer?, error?)
type SaveNoop = (string, string, types.JsonObject, types.ReceiptPosition, string) -> (boolean?, error?)
type Callbacks = {
    reserve: ((string, string, types.ReceiptPosition, string) -> (boolean?, error?))?,
    noop: SaveNoop?, receipt: Read?, receipt_requires_head: boolean?,
}
type Cover = (integer) -> (integer?, error?)
type Planned = { outcomes: { types.Outcome }, events: { types.Event }, receipt_after_fold: boolean? }
type SchemaPlan = { generation: integer, class: string, changes: { types.SchemaChange }, refused: { types.SchemaChange },
    event: types.Event? }
type Edit = (State, types.ApplyItem, types.Product) -> (types.Event?, types.Outcome?, error?)
type WriterBuild = (persist_types.Executor, types.CatalogState, integer, types.Policy, integer) -> (types.Plan?, error?)

return {
    Built = Built,
    PendingTerm = PendingTerm,
    State = State,
    Prepared = Prepared,
    PlanResult = PlanResult,
    Thread = Thread,
    Attempt = Attempt,
    PipelineBuild = PipelineBuild,
    Command = Command,
    Revisions = Revisions,
    Rebuild = Rebuild,
    Key = Key,
    Read = Read,
    SaveNoop = SaveNoop,
    Callbacks = Callbacks,
    Cover = Cover,
    Planned = Planned,
    SchemaPlan = SchemaPlan,
    Edit = Edit,
    WriterBuild = WriterBuild,
}
