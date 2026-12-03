-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local client = require("client")
local storage = require("storage")
local attachment_repo = require("attachment_repo")
local aggregate_repo = require("aggregate_repo")
local item_repo = require("item_repo")
local funcs = require("funcs")
local estimate = require("estimate")

local PLUGIN = "kickside.work.time:plugin"
local PROJECTION = "kickside.work.time:items"
local RECONCILE_BATCH = 50

type Config = { plugin: string, board_id: string, attachment_id: string }
type Body = { worker_config: Config, token: string?, reconcile_after: string?, reconcile_epoch: integer | false | nil }
type Request = {
    thread_id: string,
    projection: { id: string, kind: string, body: Body },
    range: { from_seq: integer, to_seq: integer },
}
type Signal = { type: string, role: string, body: {board_id: string, change_kind: string}, external: {external_source: string, external_id: string} }
type Result = { last_seq: integer, patch: { token: string, reconcile_after: string, reconcile_epoch: integer | false }? }
type Flip = { item_id: string, updated_seq: integer, original: integer? }
type Batch = { result: Result, flips: { Flip } }

local function run(input: Request): (Result?, error?)
    local body = input.projection.body
    local config = body.worker_config
    if config.plugin ~= PLUGIN or config.board_id ~= input.thread_id or input.projection.kind ~= PROJECTION then
        return nil, errors.new({ kind = errors.INVALID, message = "invalid Time projection registration",
            details = { code = "time_projection_binding" } })
    end
    local position = { board_id = input.thread_id, attachment_id = config.attachment_id }
    local handle, open_err = client.board()
    if not handle then return nil, open_err end
    local page, err = handle:plugin_feed({
        board_id = position.board_id, plugin = PLUGIN, kind = PROJECTION, token = body.token,
        attachment_id = position.attachment_id, projection_id = input.projection.id,
    })
    if not page then return nil, err end
    local current, schema_err = handle:get_schema({ board_id = position.board_id })
    if not current then return nil, schema_err end
    if current.generation ~= page.generation then
        return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "Work schema changed during Time projection",
            details = { code = "time_projection_schema_changed" } })
    end
    local restricted = current.compiled.visibility ~= nil
    local now_ms = time.now():unix_nano() // 1000000
    local batch, err = storage.with_db(function(db: storage.DB): (Batch?, error?)
        return storage.with_tx(db, function(tx: storage.Transaction): (Batch?, error?)
            local flips: { Flip } = {}
            local _, lock_err = attachment_repo.fence(tx, position)
            if lock_err then
                if lock_err:kind() == errors.NOT_FOUND then
                    return { result = { last_seq = input.range.to_seq }, flips = flips }, nil
                end
                return nil, lock_err
            end
            local epoch = body.reconcile_epoch or nil
            local after = body.reconcile_after or ""
            if not body.token or page.reset then
                local next_epoch, start_err = attachment_repo.start_feed(tx, position.attachment_id)
                if not next_epoch then return nil, start_err end
                epoch, after = next_epoch, ""
            end
            for _, change in ipairs(page.changes) do
                local item_id = change.item_id
                if change.life == "purged" or change.life == "moved" then
                    local _, retire_err = item_repo.retire(tx, position.attachment_id, item_id, now_ms, change.updated_seq)
                    if retire_err then return nil, retire_err end
                elseif change.life == "live" or epoch then
                    local original = change.values and change.values[estimate.ORIGINAL]
                    local current, observe_err = item_repo.observe(tx, position.attachment_id, item_id, epoch, original,
                        change.life == "live" and change.updated_seq or nil)
                    if observe_err then return nil, observe_err end
                    if current then
                        local total, total_err = aggregate_repo.total(tx, position.attachment_id, item_id)
                        if total_err then return nil, total_err end
                        if total and estimate.over(total.minutes, total.entry_count, original) ~= total.over_estimate then
                            flips[#flips + 1] = { item_id = item_id, updated_seq = change.updated_seq, original = original :: integer? }
                        end
                    end
                end
            end
            if page.done and epoch then
                local keys, list_err = item_repo.page_keys(tx, position.attachment_id, after, RECONCILE_BATCH + 1)
                if not keys then return nil, list_err end
                for i = 1, math.min(#keys, RECONCILE_BATCH) do
                    local key = keys[i]
                    if tonumber(key.feed_epoch) ~= epoch then
                        local _, retire_err = item_repo.retire(tx, position.attachment_id, key.item_id, now_ms, current.as_of :: integer)
                        if retire_err then return nil, retire_err end
                    end
                end
                if #keys > RECONCILE_BATCH then after = keys[RECONCILE_BATCH].item_id
                else epoch, after = nil, "" end
            end
            return {
                result = {
                    patch = { token = page.token, reconcile_after = after, reconcile_epoch = epoch or false },
                    last_seq = page.done and not epoch and input.range.to_seq or input.range.from_seq - 1,
                },
                flips = flips,
            }, nil
        end)
    end)
    if not batch then return nil, err end
    if #batch.flips == 0 then return batch.result, nil end

    -- Keep the recorded flags available for replay until Threads accepts the signals.
    if not restricted then
        local signals: { Signal } = {}
        for i, flip in ipairs(batch.flips) do
            signals[i] = {
                type = "kickside.work.time.events:time.over_estimate", role = "system",
                body = { board_id = position.board_id, change_kind = "estimate" },
                external = { external_source = "kickside.work.time",
                    external_id = "estimate/" .. flip.item_id .. "/" .. flip.updated_seq },
            }
        end
        local _, signal_err = funcs.call("kickside.work.time.command:threads", {
            method = "append", attachment = position.attachment_id, events = signals,
        })
        if signal_err then return nil, signal_err end
    end

    return storage.with_db(function(db: storage.DB): (Result?, error?)
        return storage.with_tx(db, function(tx: storage.Transaction): (Result?, error?)
            local _, lock_err = attachment_repo.fence(tx, position)
            if lock_err then return nil, lock_err end
            for _, flip in ipairs(batch.flips) do
                local fence, fence_err = item_repo.fence(tx, position.attachment_id, flip.item_id)
                if fence_err and not errors.is(fence_err, errors.NOT_FOUND) then return nil, fence_err end
                -- A newer estimate belongs to its own feed observation.
                if fence and fence.original_minutes == flip.original then
                    local total, total_err = aggregate_repo.total(tx, position.attachment_id, flip.item_id)
                    if total_err then return nil, total_err end
                    if total then
                        local over = estimate.over(total.minutes, total.entry_count, fence.original_minutes)
                        if over ~= total.over_estimate then
                            total.over_estimate = over
                            local _, save_err = aggregate_repo.replace_total(tx, position, flip.item_id, total)
                            if save_err then return nil, save_err end
                        end
                    end
                end
            end
            return batch.result, nil
        end)
    end)
end

return { run = run }
