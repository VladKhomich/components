-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local domain = require("domain")
local storage = require("storage")

type WhenCheck = (domain.Item, unknown) -> (boolean, error?)
type AutoBudget = { steps: integer, chain: { string } }
type AtomicPreparation = { ops: { domain.Op }, admit: (domain.Board) -> error? }
type AtomicProvider = {
    namespace: string, fingerprint: domain.JsonObject, prepare: () -> (AtomicPreparation?, error?),
    legacy_ops: (() -> ({ domain.Op }?, error?))?,
}
type SchemaSnapshot = { board: domain.Board?, declaration: domain.Declaration? }
type ReferenceNarrowing = { field: domain.Field, target_type: string, change: domain.SchemaChange }
type FieldDrop = { item: string, patch: { domain.PatchStep } }
type FieldRemovalScan = { checked: integer, steps: integer, drops: { [string]: FieldDrop }, used: { [string]: boolean } }
type SchemaPlan = {
    generation: integer, class: string, changes: { domain.SchemaChange }, refused: { domain.SchemaChange },
    maps: domain.StateMaps, declaration: domain.Declaration, compiled: domain.Compiled, digest: string,
    unchanged: boolean, claim: boolean, migrates: boolean, drops: { FieldDrop }?,
}
type ReviewedSchema = {
    head: integer, fingerprint: string,
    plan: (db: storage.Database, snapshot: SchemaSnapshot) -> (SchemaPlan?, error?),
}
-- OpPlan is the planned result of one op: its status, the events it appends and
-- the write group they join. Ops of one group share one write and one expect.
type OpPlan = {
    error: domain.CommandError?, status: string, events: { domain.Event }, group: string, item: string?, comment: string?, version: integer?, findings: { domain.Finding }?,
    guards: { [string]: integer }?, expected: integer?, head: integer?, schema_version: integer?,
    route: { id: string, model: domain.Model, region: string? }?,
}
type Planned = { plans: { OpPlan }, writes: { storage.Write }, ok: boolean }
type TransitionAuthority = { owner: string, operation: domain.Op }
type PrepareContext = {
    transition_authority: TransitionAuthority?,
    importing: boolean?,
    keyed: boolean?,
    auto: AutoBudget,
    db: storage.Executor, dialect: string, board: domain.Board, items: { [string]: domain.Item }, base: { [string]: integer },
    peer_boards: { [string]: domain.Board }?, peer_errors: { [string]: error }?,
    comments: { [string]: domain.CommentRow }, comment_base: { [string]: integer }, links: { [string]: boolean },
    head_guard: integer?, child_delta: { [string]: integer }, moves: { storage.PathMove }, access: { [string]: boolean }, actor: string, now: string,
}
type Durable = { receipt: domain.Receipt, seq: integer }
type ApplyContext = {
    transition_authority: TransitionAuthority?,
    claim_version: integer?, generation: string,
    settings: domain.Policy,
    c: domain.ThreadClient, board_id: string, request: domain.ApplyRequest, ops: { domain.Op }, hashed: string,
    claimed: boolean?, base: string?, until_at: domain.Deadline, source: string,
}
type ConfigureSelection = { schema_version: integer, as_of: integer?, generation: integer?, plugin: domain.PluginState }
type Job = { id: string, lease_token: string, execution_seq: integer, deadline: string? }
type Input = { job: Job, payload: domain.OperationLocator }
type ProcessTarget = { model: domain.Model, item: domain.StateItem, definition: domain.Process, state: domain.State }
type PackExecution = { plan: domain.PackPlan, prepared: SchemaPlan?, plugin_configs: { [string]: domain.JsonObject }? }
type StoredPackPlan = domain.PackPlan & { prepared: SchemaPlan?, plugin_configs: { [string]: domain.JsonObject }? }
type SyncRequest = { board_id: string, deadline: domain.Deadline, command_key: string?, target_seq: integer? }

type ComponentMeta = { [string]: unknown }
type ComponentRow = { component_id: string?, impl_id: string?, parent_id: string?, meta: ComponentMeta?, access_level: integer? }

type StageBindingRequest = { board_id: string, compiled: domain.Compiled, install: boolean? }

type Token = { board_id: string, item: string, visit: integer, attempt: integer }
type StageEntry = { board_id: string?, item: string?, visit: integer?, attempt: integer? }
type Completion = { token: Token, run_id: string, dataflow_id: string, flow_ref: domain.FlowRef, status: string,
    started_at: string?, ended_at: string, error: { code: string, message: string }? }
type LaunchRequest = { config: { board_id: string?, flow_ref: domain.FlowRef?, completion: { component_id: string, token_fields: { string } }? }?,
    input: StageEntry?, sink_op: string?, automation_ref: { kind: string, id: string, revision: integer }?,
    origin: string?, identity_key: string?, idempotency_key: string?, trace_context: domain.TraceContext? }
type WorkflowResult = { success: boolean, result: string?, dest_ref: { run_id: string }?,
    error: { code: string, message: string, retriable: boolean, scope: string, retry_after_ms: integer? }?, retry_after_ms: integer? }

return {
    Token = Token, StageEntry = StageEntry, Completion = Completion, LaunchRequest = LaunchRequest, WorkflowResult = WorkflowResult,
    StageBindingRequest = StageBindingRequest,
    ComponentMeta = ComponentMeta, ComponentRow = ComponentRow,
    WhenCheck = WhenCheck, AutoBudget = AutoBudget, AtomicPreparation = AtomicPreparation,
    AtomicProvider = AtomicProvider, SchemaSnapshot = SchemaSnapshot, ReferenceNarrowing = ReferenceNarrowing,
    FieldDrop = FieldDrop, FieldRemovalScan = FieldRemovalScan, SchemaPlan = SchemaPlan,
    ReviewedSchema = ReviewedSchema, OpPlan = OpPlan, Planned = Planned, TransitionAuthority = TransitionAuthority,
    PrepareContext = PrepareContext, Durable = Durable, ApplyContext = ApplyContext,
    ConfigureSelection = ConfigureSelection, Job = Job, Input = Input, ProcessTarget = ProcessTarget,
    PackExecution = PackExecution, StoredPackPlan = StoredPackPlan, SyncRequest = SyncRequest,
}
