-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")

type Facts = { usage: { [integer]: integer }, family_occupied: { [string]: boolean }, populated: boolean }
type OwnedAspect = { decl: types.AspectDecl, plugin: string? }
type Contributed = { aspects: { OwnedAspect }, vocabularies: { types.VocabularyDecl }, owners: types.SchemaOwners }
type AspectSet = { attributes: { [string]: types.Attribute }, aspects: { [string]: types.Aspect }, by_aspect: { [string]: { string } }, next_id: integer }
type RefRow = { attribute_id: integer, ctx: string, path: string, kind: string, target: string }
type UniqueRow = { attribute_id: integer, key: string }
type Usage = { [integer]: types.AttributeUsage }
type Readiness = { [string]: { types.Finding } }
type Runner = (string, types.CheckInput, integer) -> ({ types.Finding }?, error?)
type HistoryEntry = { stamp: types.HistoryStamp, changes: { types.FoldChange } }
type CheckedEvent = { kind: "checked", seq: integer, type: string, body: types.CheckedBody }
type ConfiguredEvent = { kind: "plugin_configured", seq: integer, type: string, body: types.PluginConfiguredBody }
type RebuildEvent = { kind: "plugin_rebuild", seq: integer, type: string, body: types.PluginRebuildBody }
type SubmittedEvent = { kind: "proposal_submitted", seq: integer, type: string, body: types.ProposalSubmittedBody }
type DecidedEvent = { kind: "proposal_decided", seq: integer, type: string, body: types.ProposalDecidedBody }
type AssetEvent = { kind: "asset_reserved", seq: integer, type: string, body: types.AssetReserveBody }
type ReapEvent = { kind: "assets_reaping", seq: integer, type: string, body: types.AssetReapBody }
type Event = types.FoldEvent | CheckedEvent | ConfiguredEvent | RebuildEvent | SubmittedEvent | DecidedEvent | AssetEvent | ReapEvent
type ItemRow = {
    id: string, system: { [string]: types.ColumnValue }, values: { [string]: types.ColumnValue }, sets: { [string]: { string } },
    text: string?, flags: { [string]: integer },
}
type Resolver = (string, types.PluginEntry, types.PluginEntry?) -> (types.PluginSchema?, error?)
type RetentionWindows = {
    audit_days: integer, trash_days: integer, tombstone_days: integer, proposal_days: integer,
    completed_work_days: integer, abandoned_work_days: integer, import_days: integer, pending_creation_days: integer,
}
type SweepPosition = { catalog_id: string, inclusive: integer, product_after: string, deadline_ms: integer?, pending: integer?, cleanup_turn: integer? }
type SweepProgress = {
    last_catalog_id: string?, scan_more: boolean, backlog: boolean, deferred: boolean,
    cycle: string, deadline_ms: integer?, now_ms: integer, cleanup_turn: integer,
}
type Capture = { items: { types.CapturedProposalItem }, base: { [string]: integer } }
type Shape = types.ValueShape & { vocabulary: string? }
type Mapper = (types.Ref, string, string?, types.AttributeConfig?) -> types.Ref
type Reference = { value: types.Ref, path: string, vocabulary: string?, media: types.AttributeConfig? }
type RequirementRule = { id: string, contexts: { types.Ctx }, require: { integer }, authored: { integer } }
type CheckRule = { binding: string, revision: integer?, reads: { integer }, cost: string, config: types.JsonObject }

return {
    Facts = Facts,
    OwnedAspect = OwnedAspect,
    Contributed = Contributed,
    AspectSet = AspectSet,
    RefRow = RefRow,
    UniqueRow = UniqueRow,
    Usage = Usage,
    Readiness = Readiness,
    Runner = Runner,
    HistoryEntry = HistoryEntry,
    CheckedEvent = CheckedEvent,
    ConfiguredEvent = ConfiguredEvent,
    RebuildEvent = RebuildEvent,
    SubmittedEvent = SubmittedEvent,
    DecidedEvent = DecidedEvent,
    AssetEvent = AssetEvent,
    ReapEvent = ReapEvent,
    Event = Event,
    ItemRow = ItemRow,
    Resolver = Resolver,
    RetentionWindows = RetentionWindows,
    SweepPosition = SweepPosition,
    SweepProgress = SweepProgress,
    Capture = Capture,
    Shape = Shape,
    Mapper = Mapper,
    Reference = Reference,
    RequirementRule = RequirementRule,
    CheckRule = CheckRule,
}
