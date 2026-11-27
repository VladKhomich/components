-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Pullable feeds map catalog read pages to delivery items.
local catalog_client = require("catalog_client")
local data_error = require("data_error")
local writable_sink = require("writable_sink")
local types = require("types")
local M = {}

type Config = { catalog_id: string?, families: { string }?, aspects: { string }?, channel: string? }
type Request<Cursor> = { config: Config?, cursor: Cursor?, limit: integer? }
type Item<Payload> = { item_key: string, dedup_key: string, source_version: string, occurred_at: string?, op: string, payload: Payload? }
type Result<Cursor, Payload> = { success: boolean, items: { Item<Payload> }?, next_cursor: Cursor?, has_more: boolean? } | data_error.Failure
type Publication = { release_id: string?, hash: string?, version: integer?, snapshot: types.Snapshot? }

local function invalid_config(message: string): error
    return errors.new({ kind = errors.INVALID, message = message, retryable = false,
        details = { code = "invalid_config" } })
end

function M.products(req: Request<types.ChangesCursor>): Result<types.ChangesCursor, unknown>
    local config = req.config or {}
    if not config.catalog_id or config.catalog_id == "" then
        return data_error.failure(invalid_config("config.catalog_id is required"))
    end
    local catalog, open_err = catalog_client.open()
    if open_err or not catalog then return data_error.failure(open_err :: error, "contract_unavailable") end
    local page, rerr = catalog:list_changes({ catalog_id = config.catalog_id, cursor = req.cursor, limit = req.limit, families = config.families })
    if rerr then return data_error.failure(rerr) end
    if page.gap then
        return data_error.failure(errors.new({ kind = errors.CONFLICT, message = "product cursor precedes the tombstone floor",
            details = { code = "source_gap", floor = page.gap.floor } }), "source_gap")
    end
    local items: { Item<unknown> } = {}
    for i, p in ipairs(page.items) do
        if config.aspects and p.values then
            local selected: { [string]: types.ContextValues } = {}
            for code, value in pairs(p.values) do
                for _, namespace in ipairs(config.aspects) do
                    if code:sub(1, #namespace + 1) == namespace .. "." then selected[code] = value end
                end
            end
            p.values = selected
        end
        items[i] = { item_key = p.product_id, dedup_key = p.product_id .. ":" .. p.updated_seq,
            source_version = string.format("%020d", p.updated_seq), op = p.op, payload = p.op == "upsert" and p or nil }
    end
    return { success = true, items = items, next_cursor = page.next, has_more = page.has_more }
end

function M.proposals(req: Request<types.ProposalCursor>): Result<types.ProposalCursor, types.Proposal>
    local config = req.config or {}
    if not config.catalog_id or config.catalog_id == "" then
        return data_error.failure(invalid_config("config.catalog_id is required"))
    end
    local catalog, open_err = catalog_client.open()
    if open_err or not catalog then return data_error.failure(open_err :: error, "contract_unavailable") end
    local page, rerr = catalog:list_proposals({ catalog_id = config.catalog_id, status = "pending", after = req.cursor, limit = req.limit })
    if rerr then return data_error.failure(rerr) end
    local items: { Item<types.Proposal> } = {}
    for i, p in ipairs(page.proposals) do
        items[i] = { item_key = p.proposal_id, dedup_key = p.proposal_id, source_version = p.proposal_id,
            occurred_at = p.created_at, op = "upsert", payload = p }
    end
    return { success = true, items = items, next_cursor = page.next, has_more = page.has_more }
end

local function version(seq: integer): string
    return string.format("%020d", seq)
end

function M.pull(req: Request<types.PublicationCursor>): Result<types.PublicationCursor, Publication>
    local config: Config = req.config or {}
    local catalog_id = writable_sink.trim(config.catalog_id)
    local channel = writable_sink.trim(config.channel)
    if catalog_id == "" or channel == "" then
        return data_error.failure(invalid_config("config.catalog_id and config.channel are required"), "invalid_config")
    end
    local catalog, open_err = catalog_client.open()
    if open_err or not catalog then return data_error.failure(open_err :: error, "contract_unavailable") end
    local page, err = catalog:list_publications({
        catalog_id = catalog_id, channel = channel, after = req.cursor, limit = req.limit,
    })
    if err then return data_error.publications(err) end
    if not page then return data_error.failure(errors.new({ kind = errors.INTERNAL, message = "publications read returns no page", details = { code = "internal" } })) end
    local items: { Item<Publication> } = {}
    for i, p in ipairs(page.items) do
        local item: Item<Publication> = { item_key = p.product_id, dedup_key = channel .. ":" .. p.product_id .. ":" .. p.seq,
            source_version = version(p.seq), occurred_at = p.updated_at, op = "delete" }
        if p.state == "published" then
            item.op = "upsert"
            item.payload = { release_id = p.release_id, hash = p.hash, version = p.version, snapshot = p.snapshot }
        end
        items[i] = item
    end
    return { success = true, items = items, next_cursor = page.next, has_more = page.has_more }
end

return M
