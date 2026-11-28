-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local domain = require("domain")

type Map = domain.JsonObject
type Config = { board_id: string?, where: domain.Where? }
type Request = { config: Config?, cursor: domain.ChangesCursor?, limit: integer? }
type Item = { item_key: string, dedup_key: string, source_version: string, op: string, payload: domain.ChangeItem? }
type Result = { success: boolean, items: { Item }?, next_cursor: domain.ChangesCursor?, has_more: boolean? }
type Board = { list_changes: (Board, domain.ChangesRequest) -> (domain.ChangesResult?, error?) }

type ItemWriteConfig = { board_id: string?, source: string? }
type ItemWriteInput = { values: { [string]: unknown }?, clear: { string }?, unset: { string }? }
type ItemWriteRequest = { config: ItemWriteConfig?, input: ItemWriteInput?, identity_key: string?, idempotency_key: string?, origin: string?,
    automation_ref: unknown, sink_op: string?, trace_context: domain.TraceContext? }
type ItemWriteResult = { success: true, result: string, dest_ref: { item_id: string? } } | domain.Failure
type ItemWriteBoard = { get: (ItemWriteBoard, domain.GetRequest) -> (domain.GetResult?, error?),
    apply: (ItemWriteBoard, domain.ApplyRequest) -> (domain.ApplyResult?, error?) }

return {
    ItemWriteRequest = ItemWriteRequest, ItemWriteResult = ItemWriteResult, ItemWriteBoard = ItemWriteBoard,
    Map = Map, Config = Config, Request = Request, Item = Item, Result = Result, Board = Board,
}
