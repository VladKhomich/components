-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")
local facts = require("facts")
local estimate = require("estimate")
local db = require("db")
local attachment_repo = require("attachment_repo")
local item_repo = require("item_repo")
local worklog_repo = require("worklog_repo")
local aggregate_repo = require("aggregate_repo")
local mark_repo = require("mark_repo")

type Event = { seq: integer, type: string, body: facts.Created | facts.Edited | facts.Deleted }
type Input = { thread_id: string, events: { Event }, range: { to_seq: integer } }
type Result = { body: { [string]: unknown }, last_seq: integer }
type Handler = (db.Transaction, types.Position, Event) -> error?

local function save(tx: db.Transaction, position: types.Position, event: Event,
    item: string, before: types.Entry?, after: types.Entry?): error?
    local attachment = position.attachment_id
    local fence, fence_err = item_repo.fence(tx, attachment, item)
    if fence_err then return fence_err:kind() ~= errors.NOT_FOUND and fence_err or nil end
    if not fence then return nil end

    local applied, write_err
    if not after then
        applied, write_err = worklog_repo.remove(tx, attachment, event.body.entry_id)
    elseif before then
        applied, write_err = worklog_repo.update(tx, attachment, after, event.seq)
    else
        local body = event.body :: facts.Created
        applied, write_err = worklog_repo.insert_row(tx, position, after, body.request_hash, body.created_on, event.seq)
    end
    if write_err or not applied then return write_err end

    local total, err = aggregate_repo.total(tx, attachment, item)
    if err or not total then return err end
    local minutes, sum_err = estimate.add(total.minutes - (before and before.minutes or 0), after and after.minutes or 0)
    if sum_err or not minutes then return sum_err end
    total.minutes = minutes
    total.entry_count = total.entry_count - (before and 1 or 0) + (after and 1 or 0)
    total.over_estimate = estimate.over(minutes, total.entry_count, fence.original_minutes)
    local _, save_err = aggregate_repo.replace_total(tx, position, item, total)
    if save_err then return save_err end
    if before then
        local _, remove_err = aggregate_repo.remove_daily(tx, attachment, before)
        if remove_err then return remove_err end
    end
    if after then
        local _, add_err = aggregate_repo.add_daily(tx, attachment, after)
        return add_err
    end
    return nil
end

local function create(tx: db.Transaction, position: types.Position, event: Event): error?
    local body = event.body :: facts.Created
    return save(tx, position, event, body.item_id, nil, {
        id = body.entry_id, item_id = body.item_id, person_id = body.person_id, version = 1, minutes = body.minutes,
        work_date = body.work_date, sprint_id = body.sprint_id, note = body.note,
    })
end

local function change(tx: db.Transaction, position: types.Position, event: Event): error?
    local entry, err = worklog_repo.get(tx, position, event.body.entry_id)
    -- An entry may have aged out before an edit or delete is replayed.
    if err then return err:kind() ~= errors.NOT_FOUND and err or nil end
    if not entry or entry.last_seq >= event.seq then return nil end
    local after: types.Entry?
    if event.type == facts.EDITED then
        local body = event.body :: facts.Edited
        after = { id = entry.id, item_id = entry.item_id, person_id = entry.person_id,
            version = body.version, minutes = body.minutes, work_date = body.work_date, sprint_id = body.sprint_id, note = body.note }
    end
    return save(tx, position, event, entry.item_id, entry, after)
end

local handlers: { [string]: Handler } = { [facts.CREATED] = create, [facts.EDITED] = change, [facts.DELETED] = change }

local function run(input: Input): (Result?, error?)
    local attachment, last = input.thread_id, input.range.to_seq
    local result: Result = { body = {}, last_seq = last }
    return db.with_db(function(ex: db.DB): (Result?, error?)
        return db.with_tx(ex, function(tx: db.Transaction): (Result?, error?)
            local position, err = attachment_repo.lock(tx, attachment)
            if err then return nil, err end
            if position and position.retired then return result, nil end

            local mark, mark_err = mark_repo.lock(tx, attachment)
            if mark_err or mark == nil then return nil, mark_err end
            if last <= mark then return result, nil end
            for _, event in ipairs(input.events) do
                local apply = handlers[event.type]
                if event.seq > mark and apply then
                    if not position then
                        return nil, errors.new({ kind = errors.NOT_FOUND, message = "Time attachment is unavailable",
                            details = { code = "time_attachment_missing" } })
                    end
                    local apply_err = apply(tx, position, event)
                    if apply_err then return nil, apply_err end
                end
            end
            if position then
                local _, save_err = mark_repo.set(tx, attachment, last)
                if save_err then return nil, save_err end
            end
            return result, nil
        end)
    end)
end

return { run = run }
