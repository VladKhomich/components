-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local domain = require("domain")

type Config = { board_id: string?, where: domain.Where? }
type Request = { config: Config?, cursor: domain.ChangesCursor?, limit: integer? }
type Item = { item_key: string, dedup_key: string, source_version: string, op: string, payload: domain.ChangeItem? }
type Result = { success: boolean, items: { Item }?, next_cursor: domain.ChangesCursor?, has_more: boolean? }
type Board = { list_changes: (Board, domain.ChangesRequest) -> (domain.ChangesResult?, error?) }

return {
    Config = Config, Request = Request, Item = Item, Result = Result, Board = Board,
}
