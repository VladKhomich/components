-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")

type Code = "auth_expired" | "rate_limited" | "invalid_config" | "invalid_request" | "not_found" | "conflict"
    | "permission_denied" | "provider_unavailable" | "provider_error" | "cursor_expired" | "history_unavailable"
    | "stalled" | "dependency_missing" | "idempotency_conflict" | "unknown"
type CodeOverride = Code | "source_gap" | "contract_unavailable"
type Scope = "flow" | "provider" | "item"
type NativeDetails = { code: string?, kind: string?, retryable: boolean? } & { [string]: unknown }
type Failure = { success: boolean, error: { code: Code, message: string, retriable: boolean, scope: Scope,
    details: NativeDetails } }
type SourcesConfig = { catalog_id: string?, families: { string }?, aspects: { string }?, channel: string? }
type SourcesRequest<Cursor> = { config: SourcesConfig?, cursor: Cursor?, limit: integer? }
type Item<Payload> = { item_key: string, dedup_key: string, source_version: string, occurred_at: string?, op: string, payload: Payload? }
type SourcesResult<Cursor, Payload> = { success: boolean, items: { Item<Payload> }?, next_cursor: Cursor?, has_more: boolean? } | Failure
type Publication = { release_id: string?, hash: string?, version: integer?, snapshot: types.Snapshot? }
type WriteConfig = { catalog_id: string?, source: string? }
type Input = { sku: string?, family: string?, parent_sku: string?, seq: integer?, status: string?,
    set: { types.ValueEntry }?, clear: { types.ValueEntry }?, unset: { types.ValueEntry }? }
type WriteRequest = { trace_context: types.TraceContext?, config: WriteConfig?, sink_op: string?, input: Input?, idempotency_key: string?,
    origin: string?, automation_ref: unknown, dest_ref: { product_id: string }? }
type WriteResult = { success: boolean, result: string?, dest_ref: { product_id: string? }? } | Failure
type Details = { findings: { types.Finding } }

return {
    Code = Code,
    CodeOverride = CodeOverride,
    Scope = Scope,
    NativeDetails = NativeDetails,
    Failure = Failure,
    SourcesConfig = SourcesConfig,
    SourcesRequest = SourcesRequest,
    Item = Item,
    SourcesResult = SourcesResult,
    Publication = Publication,
    WriteConfig = WriteConfig,
    WriteRequest = WriteRequest,
    WriteResult = WriteResult,
    Details = Details,
}
