-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local persist_types = require("persist_types")
local types = require("types")

type Collected = { deleted: integer, spent: integer, more: boolean, deadline_ms: integer?, error: error? }
type CatalogJobInput = types.JobInput<{ catalog_id: string? }>
type ChecksRunResult = types.SelfCompleted | { checked: boolean }
type Entry = { item: types.Product, lineage: types.Lineage }
type BlockedCatalog = { component_id: string, error: error }
type Page = { catalog_id: string, cleaned: boolean, deleted: integer }
type CleanupResult = { spent: integer, deadline_ms: integer?, deleted: integer, catalogs: integer, needs_continue: boolean, blocked: { BlockedCatalog } }
type ImportInput = types.JobInput<{ catalog_id: string, request_id: string }>
type Pruned = { removed: integer, spent: integer, more: boolean, tombstones: {persist_types.Tombstone}? }
type Cursor = { trash: string?, release_after: string?, next: integer?, archives: { [string]: persist_types.Cursor },
    cycle: string?, complete: { [string]: boolean }? }
type OwnerResult = { success: boolean, deleted: integer?, catalogs: integer?, needs_continue: boolean?, sweep_complete: boolean?, deadline_ms: integer?, error: error?, blocked: { BlockedCatalog }? }
type Reclaimed = { removed: integer, examined: integer, more: boolean }
type Retained = { removed: integer, spent: integer, more: boolean, skipped: boolean?, deadline_ms: integer?, asset_error: error? }
type CatalogInput = { catalog_id: string, reconcile: boolean? }
type SweepInput = { sweep: string, after: string }
type Progress = { done: boolean, completed_seq: integer?, checks_job: string? }
type RebuildRunResult = types.SelfCompleted | { rebuilt: boolean }
type Parked = { park: boolean, record: { status: string, error: string } }
type ReleaseModelInput = types.JobInput<{ catalog_id: string?, request_id: string? }>
type ReleaseModelBatchInput = { catalog_id: string, request_id: string, deadline: string? }
type ReleaseModelResult = types.SelfCompleted | { released: boolean }
type Payload = { catalog_id: string?, vocabulary: string?, from: string?, into: string? }
type TermMergeInput = types.JobInput<Payload>
type TermMergeBatchInput = { catalog_id: string, vocabulary: string, from: string, into: string, source: string?, deadline: string?, trace_context: types.TraceContext? }
type TermMergeRunResult = types.SelfCompleted | { merged: boolean }

return {
    Collected = Collected,
    CatalogJobInput = CatalogJobInput,
    ChecksRunResult = ChecksRunResult,
    Entry = Entry,
    BlockedCatalog = BlockedCatalog,
    Page = Page,
    CleanupResult = CleanupResult,
    ImportInput = ImportInput,
    Pruned = Pruned,
    Cursor = Cursor,
    OwnerResult = OwnerResult,
    Reclaimed = Reclaimed,
    Retained = Retained,
    CatalogInput = CatalogInput,
    SweepInput = SweepInput,
    Progress = Progress,
    RebuildRunResult = RebuildRunResult,
    Parked = Parked,
    ReleaseModelInput = ReleaseModelInput,
    ReleaseModelBatchInput = ReleaseModelBatchInput,
    ReleaseModelResult = ReleaseModelResult,
    TermMergeInput = TermMergeInput,
    TermMergeBatchInput = TermMergeBatchInput,
    TermMergeRunResult = TermMergeRunResult,
}
