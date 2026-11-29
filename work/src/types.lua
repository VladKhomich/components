-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Public Work contracts and types shared with domain rules.

-- JSON documents as decoded or encoded.
type Json = nil | boolean | number | string | { Json } | { [string]: Json }
type JsonObject = { [string]: Json }
type CommandError = { kind: string, message: string, retryable: boolean, details: { [string]: unknown }? }
type Row = { [string]: unknown }

-- Canonical values. The field's form gives which variant a value holds.
type Dec = { m: integer, e: integer }
type Quantity = { v: Dec, u: string }
type Ref = { ref: { string } }
type Record = { [string]: Value }
type Scalar = string | integer | boolean | Dec | Quantity | Ref | Record
type Value = Scalar | { Scalar }

-- Field configuration a form reads: decimal scale and range, text case and
-- pattern, reference target, record members, quantity units and currency.
type FieldConfig = {
    scale: integer?, range: { integer }?, case: string?, target: string?, item_type: string?, item_states: { string }?, members: { [string]: MemberSpec }?,
    units: { [string]: string }?, canonical: string?, currency: string?, pattern: string?, format: string?,
}
type MemberSpec = FieldConfig & { form: string, cardinality: string? }
-- ValueShape is what normalizing a value needs: its form, cardinality and config.
type ValueShape = { form: string, cardinality: string, config: FieldConfig }

-- One instant, as the RFC3339 text the threads contract takes and as nanoseconds for local checks.
type Deadline = { at: string, ns: integer }

-- The Core threads contract as boards use it.
type ThreadRequest = { [string]: unknown }
type ThreadClient = {
    prune_boundary: (self: ThreadClient, request: {thread_id: string}) -> ({thread_id: string, max_pruned_seq: integer}?, error?),
    retire_subjects: (self: ThreadClient, request: {thread_id: string, subjects: {string}}) -> ({thread_id: string, retired: integer}?, error?),
    find: (self: ThreadClient, request: ThreadRequest) -> (unknown, error?),
    ensure_thread: (self: ThreadClient, request: ThreadRequest) -> (unknown, error?),
    catch_up_projection: (self: ThreadClient, request: ThreadRequest) -> (unknown, error?),
    list_projections: (self: ThreadClient, request: ThreadRequest) -> (unknown, error?),
    register_projection: (self: ThreadClient, request: ThreadRequest) -> (unknown, error?),
    remove_projection: (self: ThreadClient, request: ThreadRequest) -> (unknown, error?),
    get_projection_cursor: (self: ThreadClient, request: ThreadRequest) -> (unknown, error?),
    append_events: (self: ThreadClient, request: ThreadRequest) -> (unknown, error?),
}
-- last_seq is the cursor position once done; it is set only once done.
type CatchUp = { done: boolean, last_seq: integer? }
-- ThreadExpect is the append guard: the thread head or one subject's version.
type ThreadExpect = { head: integer } | { subject: string, version: integer }

-- Generated tables, one set per board. A layout column holds one indexed field: key
-- and number columns hold a value's key or order value.
type ColumnValue = string | integer | boolean
type LayoutColumn = { field_id: integer, kind: string, column: string }
type Layout = { columns: { LayoutColumn }, sets: { LayoutColumn } }
-- System columns every generated row keeps (kind text or int).
type SystemColumn = { name: string, kind: string }
type GeneratedNames = { base: string, item: string, set: string }
type GeneratedTable = { names: GeneratedNames, layout: Layout, system: { SystemColumn }, indexes: { { string } }, relations: { [string]: Relation } }
-- IndexRow is one item's generated row: system values, index values by column and set keys by column.
type IndexRow = { id: string, system: { [string]: ColumnValue }, values: { [string]: ColumnValue }, sets: { [string]: { string } } }

-- Queries. A reader is a caller admitted to read one board; allows answers whether it
-- holds an access level (read, write, admin) there; actor is who it reads as, for $actor operands.
type SearchMatch = { ids: { string }, incomplete: boolean? }
type SearchResults = { scopes: { [string]: { [string]: SearchMatch } }, incomplete: boolean? }
type PredicateHooks = {
    operands: (unknown, string, string?, { PluginDecl }?) -> (OperandEnv?, error?),
    search: (Reader, unknown, Resolver) -> (Predicate?, error?),
}
type Reader = { search_model: Compiled?, search_ids: SearchResults?,
    awaiting: ((string) -> (Condition?, error?))?, scope_fence: ((ScopeProjection) -> error?)?,
    search: { string }?, board_id: string, actor: string?, plugins: { PluginDecl }?, allows: (string) -> boolean }
-- Where is a filter tree as requested; kickside.work.domain:filter reads it.
type Where = { [string]: unknown }
type Sort = { field: string, ctx: { [string]: string }?, dir: string? }
type Cursor = { id: string, phase: string?, position: string?, v: ColumnValue?, keys: { { v: ColumnValue? } }? }
type Measure = { id: string, op: "sum", field: string }
type QuerySort = { column: string, descending: boolean }
type MeasureColumn = { id: string, column: string, scale: integer, decimal_key: boolean }
type QueryColumns = { sorts: { QuerySort }, groups: { string }, measures: { MeasureColumn }?, required: boolean }
-- ColumnTarget is the generated column a filter or sort names: the value shape normalizes
-- request values, coerce maps a request shorthand onto the canonical form first, and
-- field_id names the field in the change table.
type Memberships = { [string]: { [string]: boolean } }
type ColumnTarget = { principal: boolean?, memberships: Memberships?, column: string, kind: string, set: boolean, shape: ValueShape, coerce: ((unknown) -> (unknown, error?))?, field_id: integer?, state_column: string?, order: ColumnTarget?, intervals: boolean? }
type Resolver = (string, { [string]: string }?) -> (ColumnTarget?, error?)
-- Condition is compiled SQL and its arguments in placeholder order, over alias i (generated row) and r (item row).
type Condition = { sql: string, args: { unknown }, residual: boolean?, item_row: boolean?, incomplete: boolean? }
type VisibilityCondition = (string) -> (Condition?, error?)
type FilterEnvironment = { reader: Reader, operands: OperandEnv?, relations: { [string]: Relation }, resolve: Resolver }
type FilterCompilation = { reader: Reader, operands: OperandEnv, hooks: PredicateHooks?, relations: { [string]: Relation }, resolve: Resolver, leaves: integer, values: integer }
type ScopeProjection = { plugin: string, kind: string }
type ScopeParams = { [string]: { [string]: unknown } }
type ScopeQuery = { id: string, where: ScopeParams? }
type ScopeRequest = { board_id: string, stamp: ReadStamp, params: ScopeParams, after: string?, limit: integer }
type ScopeResult = { ids: { string }, after: string? }
type SearchRequest = { board_id: string, stamp: ReadStamp, query: string, limit: integer, restricted: boolean }

type PredicateKind = "and" | "or" | "not" | "awaiting" | "column" | "id" | "set" | "state" | "member" | "match" | "history" | "relation"
-- Each edge refers to a node produced by the same compiler.
type PredicateChild = { kind: PredicateKind }
type HistoryPredicate = { kind: "history", field_id: integer, intervals: boolean?, by: string?, from: string?, to: string?,
    held: string?, before: string?, after: string? }
type RelationPredicate = { kind: "relation", q: string, children: boolean?, relation: Relation?, dir: string?, where: PredicateChild? }
type Predicate =
    { kind: "and" | "or", children: { PredicateChild } }
    | { kind: "not", child: PredicateChild }
    | { kind: "awaiting" }
    | { kind: "column" | "id" | "set", column: string, op: string, values: { ColumnValue }, upper: string? }
    | { kind: "state", column: string, value: string }
    | { kind: "member", column: string, set: boolean, keys: { string } }
    | { kind: "match", ids: { string }, incomplete: boolean? }
    | HistoryPredicate
    | RelationPredicate

-- Where a plugin's schema fragment comes from: a static template in the manifest or a
-- kickside.work:schema_provider binding.
type PluginSchemaSource = { template: JsonObject?, provider: string? }
-- A resolved fragment as the board stores it, with the provider's version and its digest.
type PluginSchema = { fragment: JsonObject, version: string?, digest: string }
-- What a provider resolves against: the board, the plugin's effective config and the copy the board holds.
type ResolveContext = { board_id: string, config: JsonObject, current: PluginSchema? }
-- Plugin is a loaded manifest.
type PluginProjection = { kind: string, worker: string, input: string, revision: integer, events: { string }, start_seq: integer? }
type PluginError = { kind: string, code: string?, message: string, floor: integer?, source: string? }
type PluginProblem = { code: string, message: string, field: string? }
type PluginLifecycle = { state: string, error: PluginError? }
type PluginProjectionState = { last_seq: integer, start_seq: integer?, parked: boolean, bootstrapping: boolean, error: unknown? }
type PluginView = { plugin: string, interface_version: integer?, title: string?, description: string?, icon: string?, category: string?, installed: boolean, active: boolean,
    attachment_id: string?, config: JsonObject?, config_schema: JsonObject?, requires: { string }, tools: { string },
    lifecycle: PluginLifecycle, projections: { [string]: PluginProjectionState }, problem: PluginProblem?,
    version: string?, digest: string?, outdated: boolean? }
type PluginTool = { id: string, access: "read" | "write" }
type PluginDescription = { placements: { JsonObject }?, capabilities: { schema: unknown?, tools: { PluginTool }?, field_types: { FieldTypeOption }?, packs: { PackDefinition }? }? }
type PluginDetachment = { board_id: string, attachment_id: string }
type PluginActivation = PluginDetachment & { config: JsonObject }
type PluginClient = {
    describe: (PluginClient, JsonObject) -> (PluginDescription?, error?),
    validate_config: (PluginClient, JsonObject) -> (boolean?, error?),
    attached: (PluginClient, PluginActivation) -> (boolean?, error?),
    detached: (PluginClient, PluginDetachment) -> (boolean?, error?),
}
type Plugin = { manifest: string, attachment_actor: string?, interface_version: integer, tools: { PluginTool }, projections: { PluginProjection }, id: string, title: string?, description: string?, icon: string?, category: string?, settings: string?, attachment: string, config_schema: JsonObject, schema: PluginSchemaSource?, requires: { string }, field_types: { FieldTypeOption }, placements: { JsonObject }, operands: { string }, ui_apps: { UIAppOption }, guards: { AuthoringChoice }, scopes: { PluginSelection }, search_resolvers: { PluginSelection }, preparers: { string }, packs: { PackDefinition }, described_digest: string? }
-- ProviderResult is what a schema_provider binding answers.
type ProviderResult = { fragment: JsonObject, version: string? }
type Provider = { resolve: (self: Provider, request: JsonObject) -> (unknown, error?) }
-- FieldType describes a data-only field type.
type FieldType = { form: string, indexes: { string }?, config_schema: JsonObject? }
type FieldTypeOption = FieldType & { id: string, title: string }

type Finding = { code: string, message: string, field: string? }

-- Declarations as callers send them. The contract's input schema checks their
-- shape at the service boundary; compile checks their meaning.
type OptionDecl = { id: string, label: string?, color: string?, order: integer?, category: string? }
type Holder = { group: string?, user: string?, service: string?, field: string? }
type FieldAccess = { read: { Holder }?, write: { Holder }? }
type FieldEdit = "editable" | "field_denied" | "read_only"
type Visibility = { field: string, levels: { { id: string, holders: { Holder } } }, bypass: string? }
type AccessCaller = { principal: PrincipalDecl, groups: { [string]: boolean }, admin: boolean }
type FieldDecl = {
    access: FieldAccess?, id: integer?, code: string, title: string?, type: string?, form: string?, cardinality: string?, options: { OptionDecl }?,
    config: FieldConfig?, index: string?, track: boolean?, intervals: boolean?, transition_only: boolean?,
    expression: string?, of: string?, fn: string?, field: string?, by: string?, where: unknown,
}
type ItemTypeDecl = {
    move_children: string?,
    id: string, title: string?, process: string, parent_types: { string | false }?, fields: { string }?, inherit: { string }?,
}
type RelationDecl = { id: string, outward: string?, inward: string?, cardinality: string?, symmetric: boolean?, from_types: { string }?, to_types: { string }? }
type PrincipalDecl = { kind: string, id: string }
type TimerEffect = { emit: string?, transition: string? }
type Timer = { id: string, after: string?, at_field: string?, by: string?, table: { [string]: string }?, interrupting: boolean?, future: boolean? } & { [string]: unknown }
type PrincipalSource = { PrincipalDecl } | { group: string } | { field: string }
type Approvals = { min: integer, from: PrincipalSource, prevent_self: boolean? }
type Release = { approvals: Approvals?, wait: string?, when: unknown }
type FlowRef = { kind: string, id: string, version: integer }
type Stage = { flow_ref: FlowRef?, stage: string, timeout: string?, max_visits: integer?, on_exhausted: string?, retry: { max: integer, backoff: string }?, on_fail: string?, on_pass: string?, on_cancel: string? }
type Region = { id: string, initial: string }
type Wip = { [string]: { limit: integer, hard: boolean? } }
type StateDecl = {
    id: string, name: string?, category: string, kind: string?, awaiting: PrincipalSource?, stage: string?, assign: { PrincipalDecl }?, require: { string }?, invariants: { string }?, due: string?, timers: { Timer }?, run: Stage?, release_when: Release?, regions: { Region }?, join: string | integer | nil,
}
type EffectDecl = { field: string, value: unknown, clear: boolean?, copy: string? }
type TransitionDecl = {
    id: string, name: string?, from: unknown, to: string, require: { string }?, set: { EffectDecl }?, auto: boolean?, people: boolean?, order: integer?,
    default: boolean?, when: unknown, guards: { string }?, preparer: string?,
}
type ProcessDecl = {
    id: string, name: string?, states: { StateDecl }, initial: string?, transitions: { TransitionDecl }?, migration: string?,
    map: { [string]: string }?,
}
type OperationalLimits = { storage_batch: integer, plugin_projection_batch: integer, plugin_discovery_batch: integer, projection_catchup_ticks: integer, cleanup_batch: integer,  rebuild_batch: integer, rebuild_batches_per_run: integer, migration_batch: integer, migration_batches_per_run: integer, rebalance_batch: integer, rebalance_batches_per_run: integer, pack_steps_per_run: integer, operation_batches_per_run: integer, plugin_batch: integer, plugin_batches_per_run: integer, command_deadline_ms: integer, read_deadline_ms: integer, retention_batch: integer, bulk_batch_items: integer, bulk_batch_ops: integer }
type PolicyDecl = { stage_timeout: string?, stage_max_visits: integer?, comments_per_item: integer?, wip: Wip?, audit: string?, audit_days: integer?, trash_days: integer?, tombstone_days: integer?, interval_days: integer? }
type PluginOwners = { [string]: { [string]: string } }
type PluginDecl = { schema: PluginSchema?, use: string, attachment_kind: string?, attachment_id: string? }
type PluginPhase = "new" | "attached" | "detached"
type PluginProgress = { projection_after: string?, scanned: boolean?, registered: integer?, refresh: string? }
type PluginAttachment = { plugin: string, attachment_id: string, impl_id: string, config: JsonObject }
type PluginState = { plugin: string, attachment_id: string, impl_id: string, config: JsonObject, phase: PluginPhase, active: boolean, revision: integer, applied_revision: integer, lifecycle: PluginLifecycle, progress: PluginProgress, stored_progress: string?, described_digest: string }
type StateMaps = { [string]: { [string]: string } }
type RemoveDecl = { fields: { string }?, item_types: { string }?, processes: { string }?, relation_types: { string }?, visibility: boolean? }
type Declaration = {
    visibility: Visibility?, key_prefix: string?, fields: { FieldDecl }?, item_types: { ItemTypeDecl }?, relation_types: { RelationDecl }?,
    processes: { ProcessDecl }?, plugins: { PluginDecl }?, scopes: { string }?, policy: PolicyDecl?, remove: RemoveDecl?,
}

-- The compiled model: what a stored declaration means. Field ids are stable
-- across renames; next_field_id is the next id to hand out.
type Option = { id: string, label: string, color: string?, order: integer, category: string? }
type Rollup = { of: string, fn: string, field: integer?, by: string?, where: unknown, reads: { integer } }
type RecomputeRange = { after: string, through: string, generation: integer }
type Field = {
    plugin: string?, transition_only: boolean?,
    id: integer, code: string, title: string?, type: string, form: string, cardinality: string, config: FieldConfig,
    formula: { expression: string, depends: { integer } }?, access: FieldAccess?, rollup: Rollup?, options: { Option }?, index: string, track: boolean, intervals: boolean,
}
type ItemType = { move_children: string?, plugin: string?, id: string, title: string, process: string, parent_types: { string | false }, fields: { string }, inherit: { string } }
type Relation = { plugin: string?, id: string, outward: string, inward: string, cardinality: string, symmetric: boolean, from_types: { string }?, to_types: { string }? }
type State = {
    id: string, name: string, category: string, kind: string, awaiting: PrincipalSource?, stage: string?, assign: { PrincipalDecl }, require: { string }, invariants: { string }?, due: string?, timers: { Timer }?, run: Stage?, release_when: Release?, regions: { Region }?, join: string | integer | nil,
}
-- Effect op is literal, actor, now, clear or copy; value holds a literal's canonical value, from the copied field.
type Effect = { field: string, op: string, value: Value?, from: string? }
type Transition = {
    id: string, name: string, from: { string }, any: boolean, to: string, require: { string }, set: { Effect }, auto: boolean, people: boolean?,
    order: integer, default: boolean, when: unknown, guards: { string }?, preparer: string?,
}
type HookActor = { id: string?, groups: { string } }
type GuardRequest = { config: JsonObject, actor: HookActor, transition: Transition?,
    item: { id: string, type: string, state: string, category: string, parent: string?, rank: string?, values: JsonObject } }
type GuardResult = { allow: boolean, findings: { Finding } }
type OperandRef = { id: string, config: JsonObject? }
type OperandRequest = { board_id: string, config: JsonObject, actor: HookActor, ref: OperandRef }
type OperandEnv = { actor: string?, now: ((integer) -> string)?, operands: { [string]: OperandResult }? }
type OperandResult = boolean | number | string | { OperandResult } | { [string]: OperandResult }
-- generation is the board generation that last changed the process definition.
type Process = {
    plugin: string?,
    id: string, name: string, initial: string, migration: string, generation: integer, states: { State }, transitions: { Transition },
}
type Policy = { stage_timeout: string?, stage_max_visits: integer?, comments_per_item: integer?, wip: Wip?, audit: string, audit_days: integer?, trash_days: integer?, tombstone_days: integer?, interval_days: integer? }
type PluginChecks = {
    field_types: { [string]: FieldTypeOption },
    inactive_type: (string, boolean) -> error,
    guards: (Compiled) -> error?,
    preparers: (Compiled) -> error?,
    scope: (Compiled, string) -> error?,
    predicate: (Compiled, unknown) -> error?,
}
type Compiled = {
    visibility: Visibility?, key_prefix: string, fields: { Field }, item_types: { ItemType }, relation_types: { Relation }, processes: { Process },
    plugins: { PluginDecl }?, scopes: { string }?, policy_overrides: PolicyDecl?, policy: Policy, next_field_id: integer, counter_field: integer?,
}
-- Model indexes a compiled schema by code and id.
type Model = {
    compiled: Compiled, fields: { [string]: Field }, by_id: { [integer]: Field }, item_types: { [string]: ItemType },
    relations: { [string]: Relation }, processes: { [string]: Process },
}

type SchemaChange = { code: string, class: string, what: string, detail: string?, to: string?, count: integer?,
    path: string?, item_type: string?, resolution: string? }
type FieldRemoval = { path: string, field: Field, item_type: string? }
-- states counts the items holding each state, by item type.
type Usage = { fields: { [integer]: integer }, items: integer, types: { [string]: integer }, links: { [string]: integer }, states: { [string]: { [string]: integer } } }
type StateUsageTarget = { item_type: string, state: string }
type UsageTargets = { item_types: { string }, links: { string }, states: { StateUsageTarget } }

-- Rows.
type Board = { memberships: Memberships?, pack: string?, pack_version: string?, pack_digest: string?, pack_base: JsonObject?, caller_error: error?,
    schema_version: integer, guard_declarations: { [string]: { [string]: AuthoringChoice } }?,
    dialect: string?, caller: AccessCaller?, board_id: string, key_prefix: string, generation: integer, compiled: Compiled, model: Model, digest: string,
    applied_seq: integer, counter: integer,
    tombstone_floor_seq: integer, layout: Layout?,
}
type Cell = { p: Value?, c: integer? }
type Document = { [string]: Cell }
type StateData = { stage_visit: integer?, visit: integer?, entered_at: string?, entered_by: string?, pending_entry: boolean?, rejected: boolean?, attempt: integer?, waiting: boolean?,
    approvals: { [string]: string }?, wait_done: boolean?, timer_due: { [string]: string }?,
    stage_delivery: { state: string, flow_ref: FlowRef }? }
type ProcessData = StateData & { stage_visits: { [string]: integer }?, region_data: { [string]: StateData }?, regions: { [string]: string }? }
type Item = {
    move_id: string?,
    moved_out: boolean?,
    findings: { Finding }?, formula_findings: { Finding }?, work: ProcessData?,
    board_id: string, item_id: string, number: integer, type: string, state: string, category: string,
    process_generation: integer, visit: integer, parent_id: string?, path: string, rank: string?, version: integer,
    created_at: string?, updated_at: string?, life: string, life_at: string?, document: Document, created_seq: integer, updated_seq: integer,
}
type StateItem = Item & { root: Item?, region: string? }
type RankRange = { offset: integer, total: integer, direction: string }

-- Events. A patch step writes (v), clears or unsets one field; before is the
-- value replaced.
type PatchStep = { f: integer, v: Value?, before: Value?, clear: boolean?, unset: boolean? }
type Target = { board: string, item: string }
type Receipt = { request_hash: string, result: JsonObject }
type EventBody = { board_id: string?, flow_ref: FlowRef?, pack: JsonObject?,
    title: string?, description: string?, icon: string?, ui_app: string?,
    operation_id: string?, processed: integer?, total: integer?, status: string?, counts: { [string]: integer }?, moved_from: Target?, moved_to: Target?, old_key: string?,
    region: string?, decision: string?, gate: string?, attempt: integer?, outcome: string?, outputs: JsonObject?, progress: JsonObject?, timer: string?, scheduled_at: string?, emitted: string?, force: boolean?,
    command_key: string?,
    plugin: string?, attachment: string?, config: JsonObject?, audit: string?, actor: string?, at: string?, source: string?, origin: JsonObject?, receipt: Receipt?,
    plugin_configs: { [string]: JsonObject }?, generation: integer?, declaration: Declaration?, compiled: Compiled?, digest: string?, class: string?, changes: { SchemaChange }?,
    item: string?, type: string?, parent: string?, previous: string?, state: string?, patch: { PatchStep }?, schema_generation: integer?, findings: { Finding }?,
    transition: string?, from: string?, to: string?, visit: integer?, auto: boolean?, from_generation: integer?, to_generation: integer?,
    state_map: { [string]: string }?, maps: StateMaps?, migrates: boolean?,
    recompute: RecomputeRange?, after: string?, before: string?, range: RankRange?, count: integer?,
    target: Target?, comment: string?, body: string?, mentions: { PrincipalDecl }?, prefix: string?, board: string?, claim_version: integer?,
}
type PatchEventBody = EventBody & { patch: { PatchStep }, schema_generation: integer }
type External = { external_source: string, external_id: string }
type TraceContext = { trace_id: string?, run_id: string?, caused_by_event_id: string?, correlation_key: string? }
type Event = { trace_context: TraceContext?, type: string, subject: string, body: EventBody, external: External? }

type BoardAccess = { read: boolean, write: boolean, delete: boolean, admin: boolean }

type BoardMeta = { title: string, description: string, icon: string, ui_app: string, applied_seq: integer? }

type DeleteResult = { success: boolean }

-- Public board read requests and results.
type ReadStamp = { as_of: integer?, generation: integer? }
type PluginContext = ReadStamp & { access: BoardAccess, attachment_id: string?, interface_version: integer, config: JsonObject?, lifecycle: PluginLifecycle, projections: { [string]: PluginProjectionState } }
type ChangeLife = "live" | "trashed" | "purged" | "moved"
type ChangeItem = { awaiting: AwaitingView?, gate: GateView?, rank: string?, life: ChangeLife?,
    item_id: string, op: string, updated_seq: integer, key: string?, type: string?, visit: integer?, process_generation: integer?, state: string | { [string]: string } | nil, category: string?, parent: string?,
    comments_truncated: boolean?, comments: { CommentRow }?, version: integer?, value_states: { [string]: string }?, values: { [string]: unknown }?,
}
type PluginFeedRequest = { board_id: string, plugin: string, attachment_id: string, projection_id: string, kind: string, token: string? }
type PluginFeed = ReadStamp & { attachment_id: string, config: JsonObject, bootstrap: boolean, reset: boolean, generation: integer, changes: { ChangeItem }, token: string, done: boolean }
type PlacementSummary = { method: string, path: string }
type ConsumerPlacement = { summary: PlacementSummary?, id: string, slot: string, tag: string?, title: string, order: integer, access: string, plugin: string, target: string }
type SchemaView = ReadStamp & { pack: JsonObject?, outdated: boolean?, plugins: { PluginView }?, extensions: { ConsumerPlacement }?, declaration: Declaration, compiled: JsonObject, digest: string, key_prefix: string, migration_error: string? }
type ApprovalView = { principal: PrincipalDecl, decision: string, at: string }
type GateView = { entered_by: PrincipalDecl, entered_at: string, approvals: { ApprovalView }, can_approve: boolean }
type AwaitingView = { since: string, by: string?, can_act: boolean, principals: { PrincipalDecl }? }
type ItemView = { board_id: string,
    id: string, key: string, type: string, state: string | { [string]: string }, category: string, visit: integer, process_generation: integer, version: integer, parent: string?, life: string,
    awaiting: AwaitingView?, gate: GateView?, findings: { Finding }?, transitions: { TransitionView }?, rank: string?, value_states: { [string]: string }, values: { [string]: unknown }, created_seq: integer, updated_seq: integer,
}
type LinkView = { type: string, direction: string, board: string?, item: string?, unavailable: boolean?, at: string }
type CommentRow = {
    comment_id: string, item_id: string, body: string, mentions: { PrincipalDecl }, author: string, version: integer,
    deleted: boolean, created_at: string, edited_at: string?,
}
type CommentView = { id: string, body: string, mentions: { PrincipalDecl }, author: string, version: integer, created_at: string, edited_at: string? }
type StageRun = { retry_at: string?, visit: integer, attempt: integer, state: string, started_at: string, finished_at: string?, outcome: string?, flow_run: string?, outputs: JsonObject?, progress: JsonObject? }
type TransitionView = { id: string, name: string, to: string, require: { string }, region: string? }
type GetResult = ReadStamp & {
    title: string?, description: string?, icon: string?,
    access: BoardAccess,
    field_edit: { [string]: FieldEdit }?,
    stage_runs: { StageRun }?,
    item: ItemView, links: { LinkView }?, children: { ItemView }?, comments: { CommentView }?, transitions: { TransitionView }?,
}
type Order = Sort | { Sort }
type BoardSelection = { string } | string
type CrossCursor = { id: string, boards: { [string]: Cursor }, frontiers: { [string]: Cursor | boolean }, selection: { string } }
type ReadBudget = { rows: integer?, deadline: string? }
type QueryRequest = { budget: ReadBudget?, include: { string }?, group_by: string?, sub_group_by: string?, group_after: string?, group_limit: integer?, measures: { Measure }?, boards: BoardSelection?, cross_after: CrossCursor?, board_id: string, where: Where?, scopes: { ScopeQuery }?, order: Order?, after: Cursor?, limit: integer?, min_seq: integer?, include_trashed: boolean?, require_complete: boolean? }
type MeasureValue = string | number
type QueryGroupRow = { field: string, value: unknown, count: integer, items: { ItemView }, after: Cursor?, measures: { [string]: MeasureValue }? }
type QueryGroup = QueryGroupRow & { groups: { QueryGroupRow }? }
type QueryResult = ReadStamp & { incomplete: boolean?, group_limited: boolean?, groups: { QueryGroup }?, group_after: string?, positions: { [string]: ReadStamp }?, cross_after: CrossCursor?, items: { ItemView }, after: Cursor?, reindexing: boolean }

-- Requests. The contract's input schema checks their shape at the service
-- boundary; the planner checks their meaning.
type TargetRef = { board: string?, item: string?, kind: string?, id: string? }
type Op = {
    input: JsonObject?,
    completion: boolean?, -- Private receiver marker; public request schemas reject this field.
    moved_from: Target?, operation_id: string?,
    visit: integer?, attempt: integer?, kind: string?, outcome: string?, outputs: JsonObject?, progress: JsonObject?, decision: string?, timer: string?, scheduled_at: string?, timer_life_at: string?, force: boolean?,
    op: string, type: string?, parent: string | boolean | nil, values: { [string]: unknown }?, clear: { string }?, unset: { string }?,
    region: string?, state: string?, item: string?, expect_version: integer?, transition: string?, target: TargetRef?, comment: string?,
    body: string?, delete: boolean?, expect_comment_version: integer?, mentions: unknown, after: unknown, before: unknown,
}
type PrepareRequest = {
    board_id: string, attachment_id: string, config: JsonObject, item: string, transition: string,
    input: JsonObject, as_of: integer, generation: integer,
}
type PrepareResult = { ops: { Op } }
type ApplyRequest = { expected_head: integer?, expected_generation: integer?, replay_only: boolean?, trace_context: TraceContext?, board_id: string, key: string?, mode: string?, ops: { Op }, source: string?, origin: JsonObject? }
type SchemaRequest = { pack: JsonObject?, trace_context: TraceContext?, plugin_configs: { [string]: JsonObject }?, board_id: string,
    declaration: Declaration, expected_generation: integer?, resolutions: { [string]: string }?, key: string?, source: string?, origin: JsonObject? }
type UpdateRequest = { board_id: string, title: string?, description: string?, icon: string?, key_prefix: string?, ui_app: string? }
type UpdateResult = { board_id: string, status: string, seq: integer?, as_of: integer? }
type CreateRequest = { pack: string?, version: string?, starter: boolean?, trace_context: TraceContext?, plugin_configs: { [string]: JsonObject }?, idempotency_key: string, title: string?, parent_id: string?, declaration: Declaration?, ui_app: string? }
type Outcome = {
    op: integer, status: string, item: string?, key: string?, version: integer?, comment: string?, findings: { Finding }?,
    error: CommandError?, rolled_back: boolean?,
}
type ApplyResult = { outcomes: { Outcome }, applied: boolean, seq: integer?, as_of: integer?, replayed: boolean? }
type SchemaResult = { generation: integer, class: string, changes: { SchemaChange }, seq: integer?, as_of: integer?, replayed: boolean? }
type SchemaPlanResult = { generation: integer, class: string, changes: { SchemaChange }, refused: { SchemaChange }, migration: string? }
type ResumeMigrationRequest = { board_id: string }
type ResumeMigrationResult = { resumed: boolean, job_id: string }
type CreateResult = { board_id: string, title: string, generation: integer?, replayed: boolean }
type BoardSummary = {
    access: BoardAccess, ui_app: string?,
    board_id: string, title: string, description: string, icon: string, key_prefix: string?, item_count: integer?, open_count: integer?, completed_count: integer?, trashed_count: integer?, generation: integer?, status: string?,
}
type ListRequest = { limit: integer?, after: integer?, ui_app: string?, include_counts: boolean? }
type ListResult = { boards: { BoardSummary }, next: integer? }
type ConfigureRequest = { trace_context: TraceContext?, board_id: string, plugin: string, config: JsonObject? }
type ConfigureResult = { attachment_id: string, seq: integer?, as_of: integer? }
type BulkRequest = { board_id: string, key: string, query: QueryRequest, ops_template: { Op } }
type OperationLocator = { deadline: string?, board_id: string, operation_id: string?, bulk_id: string?, move_id: string? }
type OperationStatus = { bulk_id: string?, move_id: string?, job_id: string, status: string, total: integer, processed: integer,
    applied: integer, unchanged: integer, invalid: integer, denied: integer, conflict: integer, unavailable: integer, error_code: string?, item: string?, items: { string }? }
type MoveMap = { type: { [string]: string }?, state: { [string]: string }?, fields: { [string]: string | boolean }?, relations: { [string]: string }? }
type MoveRequest = { board_id: string, item: string, to_board: string, key: string?, map: MoveMap }
type MoveItem = { from: string, item: string, type: string, state: string, parent: string?, values: Row, clear: { string }, version: integer, old_key: string }
type MoveLink = { item: string, type: string, target: Target }
type MovePlan = { from_board: string?, allowed: boolean, findings: { Finding }, items: { MoveItem }, links: { MoveLink }, source_seq: integer?, target_seq: integer?, to_board: string, item: string?, target_digest: string? }
type AuthoringChoice = { id: string, title: string, plugin: string, description: string?, reads: { string }, filters: JsonObject? }
type PluginSelection = { id: string, title: string, plugin: string, description: string?, reads: { string }, filters: JsonObject?,
    access: string, projection: ScopeProjection? }
type UIAppOption = { id: string, title: string }
type PluginOptions = ReadStamp & { plugins: { PluginView }, field_types: { FieldTypeOption },
    guards: { AuthoringChoice }, scopes: { AuthoringChoice }, ui_apps: { UIAppOption } }
type PluginContextRequest = { board_id: string, plugin: string }
type SchemaGetRequest = { budget: ReadBudget?, board_id: string, generation: integer?, check_plugins: boolean?, include_extensions: boolean? }
type ItemRef = { id: string?, key: string? }
type GetRequest = { budget: ReadBudget?, board_id: string?, item: ItemRef, include: { string }?, min_seq: integer? }
type StageRunsRequest = { budget: ReadBudget?, board_id: string, item: ItemRef, after: string?, limit: integer?, min_seq: integer? }
type StageRunsResult = ReadStamp & { stage_runs: { StageRun }, after: string? }
type ChangesCursor = { floor: integer?, access: string?, seq: integer, item_id: string, position: string? }
type ChangesRequest = { budget: ReadBudget?, selection: Where?, board_id: string, cursor: ChangesCursor?, limit: integer?, min_seq: integer? }
type FeedGap = { floor: integer }
type ChangesResult = ReadStamp & { items: { ChangeItem }, next: ChangesCursor, has_more: boolean, gap: FeedGap? }
type HistoryRequest = { budget: ReadBudget?, board_id: string, item: ItemRef?, before: string?, limit: integer?, min_seq: integer?, include: { string }? }
type IntervalView = { field: string, value: unknown, started_at: string, ended_at: string?, duration_ms: integer }
type HistoryEntry = {
    seq: integer, n: integer, subject: string, kind: string, field: string?, before: Json, after: Json, actor: string,
    source: string?, at: string,
}
type HistoryResult = ReadStamp & { entries: { HistoryEntry }, next: string?, intervals: { IntervalView }? }
type TimeInStateRequest = { budget: ReadBudget?, after: integer?, board_id: string, item: ItemRef, field: string?, min_seq: integer? }
type TimeInStateResult = ReadStamp & { after: integer?, field: string, periods: { IntervalView }, totals: { [string]: integer } }
type CountResult = ReadStamp & { incomplete: boolean?, total: integer?, estimated: boolean?, reindexing: boolean }
-- Link continuations are opaque and bound to the board and selector.
type LinksRequest = { budget: ReadBudget?, board_id: string, item: ItemRef?, target: Target?, direction: string?, after: string?, limit: integer?, min_seq: integer? }
type LinkPeer = { board: string?, item: string?, unavailable: boolean? }
type RelationView = { type: string, source: LinkPeer, target: LinkPeer, at: string }
type LinksResult = ReadStamp & { links: { RelationView }, after: string? }
type CommentsRequest = { budget: ReadBudget?, board_id: string, item: ItemRef, after: string?, limit: integer?, min_seq: integer? }
type CommentsResult = ReadStamp & { comments: { CommentView }, after: string? }
type BudgetUsage = { rows_scanned: integer, rows_remaining: integer, deadline_remaining_ms: integer }
type ExplainResult = ReadStamp & { incomplete: boolean?, access: BoardAccess, budget: BudgetUsage?, plan: { statement: string, args: { unknown }, indexes: { string } }, scopes: { string }, visibility: { life: boolean } }
type PackView = { id: string, title: string, view: View, revision: integer? }
type PackAutomation = { id: string, type: string, input: JsonObject, revision: integer? }
type PackData = { additive: boolean?, ui_app: string?, schema: Declaration, processes: { ProcessDecl }?, views: { PackView }, automations: { PackAutomation },
    traits: { string }, requires: { string }, starter: { items: { Op }, default: boolean } }
type PackDefinition = { id: string, title: string, version: string, icon: string, description: string, data: PackData }
type PackSummary = { id: string, title: string?, version: string?, icon: string?, description: string?, digest: string?, requires: { string }?, plugins: { PluginView }?, problem: { code: string, message: string }? }
type Pack = { id: string, title: string, version: string, icon: string, description: string, digest: string, requires: { string }, plugins: { PluginView }, data: PackData }
type PackDiscovery = { packs: { PackSummary } }
type PackRevision = { version: string, digest: string }
type FleetRow = { board_id: string, pack: string, version: string, digest: string, outdated: boolean }
type PackFleet = { boards: { FleetRow }, next: integer? }
type PackRequest = { plugin_configs: { [string]: JsonObject }?, board_id: string, pack: string, version: string?, expected_generation: integer, key: string?, starter: boolean?,
    maps: StateMaps?, resolutions: { [string]: string }?, declaration: Declaration?, trace_context: TraceContext? }
type PackConflict = { path: string, base: unknown, local_value: unknown, incoming: unknown }
type PackPlan = { pack: string, version: string, digest: string, generation: integer, class: string, changes: { SchemaChange },
    refused: { SchemaChange }, migration: string?, declaration: Declaration, conflicts: { PackConflict }, maps: StateMaps,
    views: { PackView }, automations: { PackAutomation }, traits: { string }, plugins: { string }, base: PackData, initial: boolean }
type PackResult = { operation_id: string, job_id: string, status: string, generation: integer, replayed: boolean? }
type View = {
    type: string, boards: BoardSelection?, where: Where?, order: Order?, group_by: string?, sub_group_by: string?,
    scopes: { ScopeQuery }?, columns: { string }?, card: JsonObject?, config: JsonObject?,
}
type ViewContext = { board_id: string, view: View }
type ViewRequirements = { group_by: { kinds: { string } }? }
type CreateViewRequest = { board_id: string, view: View, title: string?, personal: boolean? }
type SaveViewRequest = { view_id: string, view: View, title: string? }
type RenameViewRequest = { view_id: string, title: string }
type DeleteViewResult = { view_id: string, deleted: boolean, in_progress: boolean }
type RunViewRequest = { view_id: string, limit: integer?, after: Cursor?, cross_after: CrossCursor?, group_after: string?, group_limit: integer?, measures: { Measure }?, min_seq: integer? }
type ViewResult = { view_id: string }
type SavedView = { view_id: string, board_id: string, title: string, view: View }
type UnavailableView = { view_id: string, board_id: string, status: string }
type ViewListEntry = SavedView | UnavailableView
type ViewList = { views: { ViewListEntry }, after: string? }
type ListViewsRequest = { board_id: string, after: string?, limit: integer? }
type ContractName = "board" | "view" | "packs" | "consumer_board"
type ProcessRequest = { board_id: string?, item: string, visit: integer, key: string?, source: string?,
    origin: JsonObject?, trace_context: TraceContext? }
type ApproveRequest = ProcessRequest & { decision: string? }
type ReportRequest = ProcessRequest & { attempt: integer, kind: string?, outcome: string?, outputs: JsonObject?, progress: JsonObject? }
type BoardClient = {
    create: (BoardClient, CreateRequest) -> (CreateResult?, error?),
    update: (BoardClient, UpdateRequest) -> (UpdateResult?, error?),
    delete: (BoardClient, { board_id: string }) -> (Row?, error?),
    list: (BoardClient, ListRequest) -> (ListResult?, error?),
    get_schema: (BoardClient, SchemaGetRequest) -> (SchemaView?, error?),
    plan_schema: (BoardClient, SchemaRequest) -> (SchemaPlanResult?, error?),
    apply_schema: (BoardClient, SchemaRequest) -> (SchemaResult?, error?),
    resume_migration: (BoardClient, ResumeMigrationRequest) -> (ResumeMigrationResult?, error?),
    apply: (BoardClient, ApplyRequest) -> (ApplyResult?, error?),
    get: (BoardClient, GetRequest) -> (GetResult?, error?),
    list_changes: (BoardClient, ChangesRequest) -> (ChangesResult?, error?),
    list_history: (BoardClient, HistoryRequest) -> (HistoryResult?, error?),
    get_time_in_state: (BoardClient, TimeInStateRequest) -> (TimeInStateResult?, error?),
    query: (BoardClient, QueryRequest) -> (QueryResult?, error?),
    count: (BoardClient, QueryRequest) -> (CountResult?, error?),
    list_links: (BoardClient, LinksRequest) -> (LinksResult?, error?),
    list_comments: (BoardClient, CommentsRequest) -> (CommentsResult?, error?),
    list_stage_runs: (BoardClient, StageRunsRequest) -> (StageRunsResult?, error?),
    explain: (BoardClient, QueryRequest) -> (ExplainResult?, error?),
    configure_plugin: (BoardClient, ConfigureRequest) -> (ConfigureResult?, error?),
    approve: (BoardClient, ApproveRequest) -> (ApplyResult?, error?),
    report: (BoardClient, ReportRequest) -> (ApplyResult?, error?),
    bulk: (BoardClient, BulkRequest) -> (OperationStatus?, error?),
    bulk_status: (BoardClient, OperationLocator) -> (OperationStatus?, error?),
    cancel_bulk: (BoardClient, OperationLocator) -> (OperationStatus?, error?),
    plan_move: (BoardClient, MoveRequest) -> (MovePlan?, error?),
    move: (BoardClient, MoveRequest) -> (OperationStatus?, error?),
    move_status: (BoardClient, OperationLocator) -> (OperationStatus?, error?),
    list_packs: (BoardClient, {}) -> (PackDiscovery?, error?),
    pack_plan: (BoardClient, PackRequest) -> (PackPlan?, error?),
    pack_apply: (BoardClient, PackRequest) -> (PackResult?, error?),
    plugin_context: (BoardClient, PluginContextRequest) -> (PluginContext?, error?),
    schema_options: (BoardClient, { board_id: string }) -> (PluginOptions?, error?),
    plugin_feed: (BoardClient, PluginFeedRequest) -> (PluginFeed?, error?),
}
type ViewClient = {
    create: (ViewClient, CreateViewRequest) -> (ViewResult?, error?),
    save: (ViewClient, SaveViewRequest) -> (ViewResult?, error?),
    rename: (ViewClient, RenameViewRequest) -> (ViewResult?, error?),
    delete: (ViewClient, { view_id: string }) -> (DeleteViewResult?, error?),
    run: (ViewClient, RunViewRequest) -> (QueryResult?, error?),
    get: (ViewClient, { view_id: string }) -> (SavedView?, error?),
    list: (ViewClient, ListViewsRequest) -> (ViewList?, error?),
}
type PacksClient = { list: (PacksClient, { pack: string?, limit: integer?, after: integer? }) -> (PackFleet?, error?) }
type ConsumerBoardClient = { get_schema: (ConsumerBoardClient, SchemaGetRequest) -> (SchemaView?, error?) }
type Failure = { success: boolean, error: { code: string, message: string, retriable: boolean, scope: string, kind: string, details: unknown } }

type WhenCheck = (Item, unknown) -> (boolean, error?)
type AutoBudget = { steps: integer, chain: { string } }
type GuardCheck = (Board, Item, Transition?, { string }?) -> (boolean, { Finding }?, error?)
type Run = { actor: string, at: string, principal: PrincipalDecl?, principal_error: error?,
    check: WhenCheck, guard: GuardCheck, budget: AutoBudget }

-- OpPlan is the planned result of one op: its status, the events it appends and
-- the write group they join. Ops of one group share one write and one expect.
type OpPlan = {
    error: CommandError?, status: string, events: { Event }, group: string, item: string?, comment: string?, version: integer?, findings: { Finding }?,
    guards: { [string]: integer }?, expected: integer?, head: integer?, schema_version: integer?,
    route: { id: string, model: Model, region: string? }?,
}
type Write = {
    group: string, thread_id: string?, events: { Event }, ops: { integer }, expect_subject: string?, expect_version: integer?, expect_head: integer?,
    expect_schema_version: integer?, guards: { [string]: integer }?, caller_expect: boolean,
}

type OperationRow = { deadline: Deadline?, board_id: string, operation_id: string, kind: string,
    request_hash: string, actor_id: string, actor_context: string, data: Row, status: string, processed: integer,
    counts: { [string]: integer }, error_code: string?, job_id: string }

type RetentionCutoffs = { trash: string, tombstone: string, audit: string, interval: string }
type RetentionVisit = { board_id: string, floor: integer, boundary: integer, after: string?, cutoffs: RetentionCutoffs, windows: { [string]: integer } }

return {
    RetentionCutoffs = RetentionCutoffs, RetentionVisit = RetentionVisit,
    OperationRow = OperationRow,
    OpPlan = OpPlan, Write = Write,
    Run = Run, AutoBudget = AutoBudget, WhenCheck = WhenCheck,
    Json = Json, JsonObject = JsonObject, CommandError = CommandError, Row = Row, Dec = Dec, Quantity = Quantity,
    Ref = Ref, Record = Record, Scalar = Scalar, Value = Value, FieldConfig = FieldConfig, MemberSpec = MemberSpec,
    ValueShape = ValueShape, Deadline = Deadline, ThreadRequest = ThreadRequest, ThreadClient = ThreadClient,
    CatchUp = CatchUp, ThreadExpect = ThreadExpect, ColumnValue = ColumnValue, LayoutColumn = LayoutColumn,
    Layout = Layout, SystemColumn = SystemColumn, GeneratedNames = GeneratedNames, GeneratedTable = GeneratedTable,
    IndexRow = IndexRow, SearchMatch = SearchMatch, SearchResults = SearchResults, PredicateHooks = PredicateHooks, Reader = Reader, Where = Where,
    Sort = Sort, Cursor = Cursor, Measure = Measure, Memberships = Memberships,
    QuerySort = QuerySort, MeasureColumn = MeasureColumn, QueryColumns = QueryColumns,
    ColumnTarget = ColumnTarget, Resolver = Resolver, Condition = Condition, VisibilityCondition = VisibilityCondition,
    FilterEnvironment = FilterEnvironment, FilterCompilation = FilterCompilation, Predicate = Predicate,
    PredicateChild = PredicateChild, HistoryPredicate = HistoryPredicate, RelationPredicate = RelationPredicate,
    ScopeProjection = ScopeProjection, ScopeParams = ScopeParams, ScopeQuery = ScopeQuery, ScopeRequest = ScopeRequest, ScopeResult = ScopeResult,
    SearchRequest = SearchRequest, PluginSelection = PluginSelection,
    PluginSchemaSource = PluginSchemaSource, PluginSchema = PluginSchema, ResolveContext = ResolveContext,
    PluginProjection = PluginProjection, PluginError = PluginError, PluginProblem = PluginProblem,
    PluginLifecycle = PluginLifecycle, PluginProjectionState = PluginProjectionState, PluginView = PluginView,
    Plugin = Plugin, PluginTool = PluginTool, PluginDescription = PluginDescription, PluginClient = PluginClient, ProviderResult = ProviderResult, Provider = Provider, FieldType = FieldType,
    FieldTypeOption = FieldTypeOption, Finding = Finding, OptionDecl = OptionDecl, Holder = Holder,
    FieldAccess = FieldAccess, FieldEdit = FieldEdit, Visibility = Visibility, AccessCaller = AccessCaller,
    FieldDecl = FieldDecl, ItemTypeDecl = ItemTypeDecl, RelationDecl = RelationDecl, PrincipalDecl = PrincipalDecl,
    TimerEffect = TimerEffect, Timer = Timer, PrincipalSource = PrincipalSource, Approvals = Approvals,
    Release = Release, FlowRef = FlowRef, Stage = Stage, Region = Region,
    Wip = Wip, StateDecl = StateDecl, EffectDecl = EffectDecl, TransitionDecl = TransitionDecl,
    ProcessDecl = ProcessDecl, OperationalLimits = OperationalLimits,
    PolicyDecl = PolicyDecl, PluginOwners = PluginOwners, PluginDecl = PluginDecl, PluginProgress = PluginProgress,
    PluginActivation = PluginActivation, PluginDetachment = PluginDetachment, PluginPhase = PluginPhase,
    PluginAttachment = PluginAttachment, PluginState = PluginState, StateMaps = StateMaps, RemoveDecl = RemoveDecl,
    Declaration = Declaration, Option = Option, Rollup = Rollup, RecomputeRange = RecomputeRange, Field = Field,
    ItemType = ItemType, Relation = Relation, State = State, Effect = Effect, Transition = Transition,
    HookActor = HookActor, GuardRequest = GuardRequest, GuardResult = GuardResult, OperandRequest = OperandRequest,
    OperandRef = OperandRef, OperandEnv = OperandEnv, OperandResult = OperandResult, Process = Process, Policy = Policy,
    PluginChecks = PluginChecks, Compiled = Compiled, Model = Model, SchemaChange = SchemaChange, FieldRemoval = FieldRemoval, Usage = Usage,
    StateUsageTarget = StateUsageTarget, UsageTargets = UsageTargets, Board = Board, Cell = Cell, Document = Document,
    ProcessData = ProcessData, Item = Item, StateItem = StateItem, RankRange = RankRange, PatchStep = PatchStep,
    Target = Target, Receipt = Receipt, EventBody = EventBody, PatchEventBody = PatchEventBody, External = External,
    TraceContext = TraceContext, Event = Event, BoardAccess = BoardAccess, BoardMeta = BoardMeta,
    DeleteResult = DeleteResult, ReadStamp = ReadStamp,
    PluginContext = PluginContext, ChangeLife = ChangeLife, ChangeItem = ChangeItem,
    PluginFeedRequest = PluginFeedRequest, PluginFeed = PluginFeed, ConsumerPlacement = ConsumerPlacement, PlacementSummary = PlacementSummary,
    SchemaView = SchemaView, ApprovalView = ApprovalView, GateView = GateView, AwaitingView = AwaitingView,
    ItemView = ItemView, LinkView = LinkView, CommentRow = CommentRow, CommentView = CommentView, StageRun = StageRun,
    PrepareRequest = PrepareRequest, PrepareResult = PrepareResult,
    TransitionView = TransitionView, GetResult = GetResult, Order = Order, BoardSelection = BoardSelection,
    CrossCursor = CrossCursor, ReadBudget = ReadBudget, QueryRequest = QueryRequest, MeasureValue = MeasureValue,
    QueryGroupRow = QueryGroupRow, QueryGroup = QueryGroup, QueryResult = QueryResult, BoardClient = BoardClient,
    ViewClient = ViewClient, PacksClient = PacksClient, ConsumerBoardClient = ConsumerBoardClient, ContractName = ContractName,
    TargetRef = TargetRef, Op = Op, ApplyRequest = ApplyRequest, SchemaRequest = SchemaRequest,
    UpdateRequest = UpdateRequest, UpdateResult = UpdateResult, CreateRequest = CreateRequest, Outcome = Outcome,
    ApplyResult = ApplyResult, SchemaResult = SchemaResult, SchemaPlanResult = SchemaPlanResult,
    ResumeMigrationRequest = ResumeMigrationRequest, ResumeMigrationResult = ResumeMigrationResult,
    CreateResult = CreateResult, BoardSummary = BoardSummary, ListRequest = ListRequest, ListResult = ListResult,
    ConfigureRequest = ConfigureRequest, ConfigureResult = ConfigureResult, BulkRequest = BulkRequest,
    OperationLocator = OperationLocator, OperationStatus = OperationStatus, MoveMap = MoveMap,
    MoveRequest = MoveRequest, MoveItem = MoveItem, MoveLink = MoveLink, MovePlan = MovePlan,
    PluginOptions = PluginOptions, AuthoringChoice = AuthoringChoice, UIAppOption = UIAppOption, PluginContextRequest = PluginContextRequest, SchemaGetRequest = SchemaGetRequest,
    ItemRef = ItemRef, GetRequest = GetRequest, StageRunsRequest = StageRunsRequest, StageRunsResult = StageRunsResult,
    ChangesCursor = ChangesCursor, ChangesRequest = ChangesRequest, FeedGap = FeedGap, ChangesResult = ChangesResult,
    HistoryRequest = HistoryRequest, IntervalView = IntervalView, HistoryEntry = HistoryEntry,
    HistoryResult = HistoryResult, TimeInStateRequest = TimeInStateRequest, TimeInStateResult = TimeInStateResult,
    CountResult = CountResult, LinksRequest = LinksRequest,
    LinkPeer = LinkPeer, RelationView = RelationView, LinksResult = LinksResult, CommentsRequest = CommentsRequest,
    CommentsResult = CommentsResult, BudgetUsage = BudgetUsage, ExplainResult = ExplainResult, PackView = PackView,
    PackAutomation = PackAutomation, PackData = PackData, PackDefinition = PackDefinition, PackSummary = PackSummary, Pack = Pack,
    PackDiscovery = PackDiscovery, PackRevision = PackRevision, FleetRow = FleetRow, PackFleet = PackFleet,
    PackRequest = PackRequest, PackConflict = PackConflict, PackPlan = PackPlan, PackResult = PackResult, View = View,
    ViewContext = ViewContext, ViewRequirements = ViewRequirements,
    CreateViewRequest = CreateViewRequest, SaveViewRequest = SaveViewRequest, RenameViewRequest = RenameViewRequest,
    DeleteViewResult = DeleteViewResult, RunViewRequest = RunViewRequest, ViewResult = ViewResult,
    SavedView = SavedView, ViewListEntry = ViewListEntry, ViewList = ViewList, ListViewsRequest = ListViewsRequest,
    Failure = Failure,
}
