-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local domain = require("domain")
type Pair = { projection: { id: string, body: unknown }, cursor: { last_seq: integer, status: string, last_error: unknown? } }
type Config = { board_id: string, plugin: string, attachment_id: string, config: domain.JsonObject,
    input: string, start_seq: integer, revision: integer }
type Body = { worker_config: Config, token: string?, meta: { worker_ref: string }? }
type Definition = { id: string, kind: string, projection_key: string, body: unknown }
type Page = { projections: { Definition }, projections_has_more: boolean, projections_cursor: string? }
type Rebuild = { plugin: string, schema_version: integer, trace_context: domain.TraceContext? }
type BatchResult = { done: boolean?, inspected: integer?, seq: integer? }
type Manifest = { meta: unknown, data: unknown, owner: string, version: string? }
type Catalog = { [string]: Manifest }
type Migrations = { [string]: { [string]: { string } } }
return { Config = Config, Body = Body, Definition = Definition, Page = Page, Pair = Pair,
    Rebuild = Rebuild, BatchResult = BatchResult, Catalog = Catalog, Migrations = Migrations }
