-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local storage = require("storage")
local types = require("types")
local dates = require("dates")
local work_store = require("work_store")
local access = require("access")
local estimate = require("estimate")
local worklog_repo = require("worklog_repo")
local aggregate_repo = require("aggregate_repo")
local attachment_repo = require("attachment_repo")
local item_repo = require("item_repo")
local mark_repo = require("mark_repo")

local BATCH = 50
local SCOPE_BATCH = 4
local DAY = 24 * time.HOUR
local DATE = "2006-01-02"

type Result = { success: boolean, deleted: integer, needs_continue: boolean?, deadline_ms: integer?, error: error? }
type Scope = { attachment_id: string, item_id: string? }

local function locked(db: storage.DB, attachment: string,
    apply: (storage.Transaction, types.Position) -> (integer?, error?)): (integer?, error?)
    return storage.with_tx(db, function(tx: storage.Transaction): (integer?, error?)
        local position, err = attachment_repo.lock(tx, attachment)
        if err then return nil, err end
        if not position then return 0, nil end
        return apply(tx, position)
    end)
end

local function remove_log(tx: storage.Transaction, position: types.Position, entry: types.Entry, expired: boolean): (integer?, error?)
    local attachment = position.attachment_id
    local total, err = aggregate_repo.total(tx, attachment, entry.item_id)
    if err or not total then return nil, err end
    total.minutes = total.minutes - entry.minutes
    total.entry_count = total.entry_count - 1
    total.over_estimate = false
    if expired and total.entry_count > 0 then
        local board, board_err = work_store.board(tx, position.board_id)
        if board_err then return nil, board_err end
        local item, item_err = work_store.item(tx, position.board_id, entry.item_id)
        if item_err then return nil, item_err end
        local original = board and item and item.life ~= "purged" and access.original(board, item)
        total.over_estimate = estimate.over(total.minutes, total.entry_count, original)
    end
    local _, remove_err = worklog_repo.remove(tx, attachment, entry.id)
    if remove_err then return nil, remove_err end
    local _, daily_err = aggregate_repo.remove_daily(tx, attachment, entry)
    if daily_err then return nil, daily_err end
    local _, save_err = aggregate_repo.replace_total(tx, position, entry.item_id, total)
    if save_err then return nil, save_err end
    local receipts, receipt_err = worklog_repo.delete_receipt(tx, attachment, entry.id)
    if receipt_err or receipts == nil then return nil, receipt_err end
    return 1 + receipts, nil
end

local function expire(db: storage.DB, cutoff: string, receipts: boolean): (integer?, error?)
    local eligible, err = worklog_repo.expired(db, cutoff, BATCH, receipts)
    if err or not eligible then return nil, err end
    local grouped: { [string]: { string } } = {}
    for _, key in ipairs(eligible) do
        local keys = grouped[key.attachment_id] or {}
        keys[#keys + 1], grouped[key.attachment_id] = key.entry_id, keys
    end
    local deleted = 0
    for attachment, keys in pairs(grouped) do
        local count, write_err = locked(db, attachment, function(tx: storage.Transaction, position: types.Position): (integer?, error?)
            local removed = 0
            for _, key in ipairs(keys) do
                local n, remove_err
                if receipts then
                    n, remove_err = worklog_repo.delete_receipt(tx, attachment, key, cutoff)
                else
                    local entry, err = worklog_repo.get(tx, position, key, cutoff)
                    if err then return nil, err end
                    n = 0
                    if entry then n, remove_err = remove_log(tx, position, entry, true) end
                end
                if remove_err or n == nil then return nil, remove_err end
                removed = removed + n
            end
            return removed, nil
        end)
        if write_err or count == nil then return nil, write_err end
        deleted = deleted + count
    end
    return deleted, nil
end

local function drain_scope(tx: storage.Transaction, position: types.Position, item: string?): (integer?, error?)
    local attachment = position.attachment_id
    local logs, err = worklog_repo.page_scope(tx, attachment, item, BATCH, false)
    if err or not logs then return nil, err end
    local deleted = 0
    for _, log in ipairs(logs) do
        local entry, read_err = worklog_repo.get(tx, position, log.entry_id)
        if read_err or not entry then return nil, read_err end
        local n, remove_err = remove_log(tx, position, entry, false)
        if remove_err or n == nil then return nil, remove_err end
        deleted = deleted + n
    end
    if #logs == BATCH then return deleted, nil end

    local receipts, receipt_err = worklog_repo.page_scope(tx, attachment, item, BATCH, true)
    if receipt_err or not receipts then return nil, receipt_err end
    for _, receipt in ipairs(receipts) do
        local _, remove_err = worklog_repo.delete_receipt(tx, attachment, receipt.entry_id)
        if remove_err then return nil, remove_err end
    end
    deleted = deleted + #receipts
    if #receipts == BATCH then return deleted, nil end

    local _, finish_err
    if item then
        _, finish_err = item_repo.drain(tx, attachment, item)
    else
        local keys, key_err = item_repo.remove_keys(tx, attachment, BATCH)
        if key_err or keys == nil then return nil, key_err end
        deleted = deleted + keys
        if keys == BATCH then return deleted, nil end
        local _, mark_err = mark_repo.delete(tx, attachment)
        if mark_err then return nil, mark_err end
        _, finish_err = attachment_repo.drain(tx, attachment)
    end
    if finish_err then return nil, finish_err end
    return deleted, nil
end

local function retire(db: storage.DB, scopes: { Scope }): (integer?, error?)
    local deleted = 0
    for _, scope in ipairs(scopes) do
        local count, failure = locked(db, scope.attachment_id, function(tx: storage.Transaction, position: types.Position): (integer?, error?)
            return drain_scope(tx, position, scope.item_id)
        end)
        if failure or count == nil then return nil, failure end
        deleted = deleted + count
    end
    return deleted, nil
end

local function deadline(db: storage.DB, receipts: boolean, days: integer): (integer?, error?)
    local date, err = worklog_repo.oldest_date(db, receipts)
    if err or not date then return nil, err end
    local day, parse_err = time.parse(DATE, date)
    if parse_err or not day then return nil, parse_err end
    return day:add(days * DAY):unix_nano() // 1000000, nil
end

local function pass(db: storage.DB, now: time.Time): Result
    local today, cutoff = dates.dates(now)
    local attachments, attachment_err = attachment_repo.retired(db, SCOPE_BATCH)
    if attachment_err or not attachments then return { success = false, deleted = 0, error = attachment_err } end
    local retired, err = retire(db, attachments)
    if err or retired == nil then return { success = false, deleted = 0, error = err } end
    local item_scopes, scope_err = item_repo.retired(db, SCOPE_BATCH)
    if scope_err or not item_scopes then return { success = false, deleted = retired, error = scope_err } end
    local items, item_err = retire(db, item_scopes)
    if item_err or items == nil then return { success = false, deleted = retired, error = item_err } end
    local expired, log_err = expire(db, cutoff, false)
    local deleted = retired + items
    if log_err or expired == nil then return { success = false, deleted = deleted, error = log_err } end
    local receipts, receipt_err = expire(db, today, true)
    deleted = deleted + expired
    if receipt_err or receipts == nil then return { success = false, deleted = deleted, error = receipt_err } end
    deleted = deleted + receipts

    local left, left_err = attachment_repo.retired(db, 1)
    if left_err or not left then return { success = false, deleted = deleted, error = left_err } end
    if left[1] then return { success = true, deleted = deleted, needs_continue = true } end
    local left_items, left_item_err = item_repo.retired(db, 1)
    if left_item_err or not left_items then return { success = false, deleted = deleted, error = left_item_err } end
    if left_items[1] then return { success = true, deleted = deleted, needs_continue = true } end

    local log_deadline, deadline_err = deadline(db, false, 365)
    if deadline_err then return { success = false, deleted = deleted, error = deadline_err } end
    local receipt_deadline, next_err = deadline(db, true, 1)
    if next_err then return { success = false, deleted = deleted, error = next_err } end
    local next_ms = (log_deadline and receipt_deadline and math.min(log_deadline, receipt_deadline)
        or log_deadline or receipt_deadline) :: integer?
    local due = next_ms ~= nil and next_ms <= now:unix_nano() // 1000000
    return { success = true, deleted = deleted, needs_continue = due, deadline_ms = not due and next_ms or nil }
end

local function run(_input: unknown): Result
    local deleted = 0
    local result, err = storage.with_db(function(db: storage.DB): (Result?, error?)
        local outcome = pass(db, time.now())
        deleted = outcome.deleted
        return outcome, outcome.error
    end)
    return result or { success = false, deleted = deleted, error = err }
end

return { run = run }
