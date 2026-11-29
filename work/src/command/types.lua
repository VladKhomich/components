-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local domain = require("domain")
local storage = require("storage")

type AtomicPreparation = { ops: { domain.Op }, admit: (domain.Board) -> error? }
type Preparation = {
    namespace: string, fingerprint: domain.JsonObject, prepare: () -> (AtomicPreparation?, error?),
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
type Planned = { plans: { domain.OpPlan }, writes: { domain.Write }, ok: boolean }
type PreparedTransition = domain.ReadStamp & { binding: string, compiled: domain.Compiled }
type TransitionAuthority = { owner: string, operation: domain.Op }
type PrepareContext = {
    transition_authority: TransitionAuthority?,
    importing: boolean?,
    keyed: boolean?,
    auto: domain.AutoBudget, principal: domain.PrincipalDecl?, principal_error: error?,
    db: storage.Executor, dialect: string, board: domain.Board, items: { [string]: domain.Item }, base: { [string]: integer },
    peer_boards: { [string]: domain.Board }?, peer_errors: { [string]: error }?,
    comments: { [string]: domain.CommentRow }, comment_base: { [string]: integer }, links: { [string]: boolean },
    head_guard: integer?, child_delta: { [string]: integer }, moves: { storage.PathMove }, access: { [string]: boolean }, actor: string, now: string,
}
type Durable = { receipt: domain.Receipt, seq: integer }
type Command = {
    board_id: string?, access: integer, trace_kind: string?, source: string, origin: domain.JsonObject?,
    trace_context: domain.TraceContext?, key: string?, namespace: string?, fingerprint: string?,
    groups: { string }?, expected_head: integer?, replay_only: boolean?, deadline: domain.Deadline?,
}
type PlanContext = {
    board_id: string, actor: string, at: string, head: integer, deadline: domain.Deadline,
    keyed: boolean, indices: { integer }?,
}
type WritePlan = {
    as_of: integer, outcomes: { domain.Outcome }, writes: { domain.Write },
    audit: string?, refused: boolean?, fence_head: boolean?,
}
type ApplyContext = {
    command: Command, actor: string, at: string, c: domain.ThreadClient, board_id: string,
    claimed: boolean?, claim_version: integer?, prune_boundary: integer?, generation: string, base: string?, until_at: domain.Deadline,
}
type ConfigureSelection = { schema_version: integer, as_of: integer?, generation: integer?, plugin: domain.PluginState }
type PluginProjectionConfig = { config: domain.JsonObject, input: string, start_seq: integer, revision: integer }
type PluginProjectionRegistration = { projection: { body: unknown }, cursor: { status: string } }
type PluginProjectionBody = { worker_config: PluginProjectionConfig, meta: { worker_ref: string }?, events: { input: { { type: string } } }? }
type PluginProjectionPage = { projections: { { id: string, kind: string, projection_key: string } },
    projections_has_more: boolean, projections_cursor: string? }
type PluginRebuild = { board_id: string, plugin: string, schema_version: integer, trace_context: domain.TraceContext? }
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

type BatchRequest = { board_id: string, deadline: string?, trace_context: domain.TraceContext? }
type BatchResult = { candidates: integer, moved: integer, stranded: integer }

return {
    BatchRequest = BatchRequest, BatchResult = BatchResult,
    Token = Token, StageEntry = StageEntry, Completion = Completion, LaunchRequest = LaunchRequest, WorkflowResult = WorkflowResult,
    StageBindingRequest = StageBindingRequest,
    ComponentMeta = ComponentMeta, ComponentRow = ComponentRow,
    AtomicPreparation = AtomicPreparation,
    Preparation = Preparation, SchemaSnapshot = SchemaSnapshot, ReferenceNarrowing = ReferenceNarrowing,
    FieldDrop = FieldDrop, FieldRemovalScan = FieldRemovalScan, SchemaPlan = SchemaPlan,
    ReviewedSchema = ReviewedSchema, Planned = Planned,
    PreparedTransition = PreparedTransition, TransitionAuthority = TransitionAuthority,
    PrepareContext = PrepareContext, Durable = Durable, ApplyContext = ApplyContext,
    Command = Command, PlanContext = PlanContext, WritePlan = WritePlan,
    ConfigureSelection = ConfigureSelection, Job = Job, Input = Input, ProcessTarget = ProcessTarget,
    PluginProjectionConfig = PluginProjectionConfig, PluginProjectionRegistration = PluginProjectionRegistration,
    PluginProjectionBody = PluginProjectionBody, PluginProjectionPage = PluginProjectionPage, PluginRebuild = PluginRebuild,
    PackExecution = PackExecution, StoredPackPlan = StoredPackPlan, SyncRequest = SyncRequest,
}
