-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local funcs = require("funcs")
local security = require("security")
local time = require("time")
local uuid = require("uuid")
local json = require("json")
local types = require("types")
local board = require("board")
local component = require("component")
local identity = require("identity")
local input = require("input")
local dates = require("dates")
local estimate = require("estimate")
local rounding = require("rounding")
local facts = require("facts")
local config = require("config")
local canonical_json = require("canonical_json")
local storage = require("storage")
local attachment_repo = require("attachment_repo")
local item_repo = require("item_repo")
local aggregate_repo = require("aggregate_repo")
local worklog_repo = require("worklog_repo")
local sprint_reference = require("sprint_reference")

local PLUGIN = "kickside.work.time:plugin"
local THREADS = "kickside.work.time.command:threads"
local CHANGED = "kickside.work.time.events:worklog.changed"
local OVER = "kickside.work.time.events:time.over_estimate"

type Request = types.Create & types.Edit
type Receipt = { event: { seq: integer, body: string }? }
type Head = { subject_version: integer }
type Appended = { max_seq: integer, duplicates: integer }

local function problem(kind: string, code: string, message: string): error
    return errors.new({ kind = kind, message = message, details = { code = code } })
end

local function item_changed(): error
    return errors.new({ kind = errors.CONFLICT, retryable = true, message = "The item's time ledger changed",
        details = { code = "time_item_changed" } })
end

local function external_part(value: string): string
    return (value:gsub("[^%w%-.~_]", function(byte: string): string
        return ("%%%02X"):format(byte:byte())
    end))
end

local function replay(attachment: string, key: string, digest: string): (types.Result?, error?)
    local raw, err = funcs.call(THREADS, { method = "receipt", attachment = attachment, external_id = key })
    local event = raw and (raw :: Receipt).event
    if err or not event then return nil, err end
    local decoded, decode_err = json.decode(event.body)
    if decode_err then return nil, decode_err end
    local fact = decoded :: facts.Created
    if fact.request_hash ~= digest then
        return nil, problem(errors.CONFLICT, "worklog_key_conflict", "Replay key already belongs to another worklog request")
    end
    local _, catch_err = funcs.call(THREADS, { method = "catch_up", attachment = attachment, target = event.seq })
    if catch_err then return nil, catch_err end
    return { id = fact.entry_id, version = 1, replayed = true }, nil
end

local function run(raw: unknown, operation: string): (types.Result?, error?)
    local invalid = input.validate(raw, operation)
    if invalid then return nil, invalid end
    local request = raw :: Request
    local actor = security.actor()
    local principal = identity.principal_of_key(actor and actor:id())
    if not principal or principal.kind ~= "user" then
        return nil, problem(errors.PERMISSION_DENIED, "person_required", "Work Time requires an authenticated person")
    end
    local person = principal.id :: string
    local handle, open_err = board.board()
    if not handle then return nil, open_err end
    local context, select_err = handle:plugin_context({ board_id = request.board_id, plugin = PLUGIN })
    if select_err or not context then return nil, select_err end
    if not context.access.write then
        return nil, problem(errors.PERMISSION_DENIED, "worklog_write_denied", "Board WRITE is required to log time")
    end
    local attachment = context.attachment_id
    if not attachment then return nil, input.missing() end
    local _, access_err = component.validate_access(attachment, component.ACCESS.WRITE)
    if access_err then return nil, access_err end

    local position = { board_id = request.board_id, attachment_id = attachment }
    local creating = operation == "create"
    local prior: types.Entry?
    local item_id = request.item
    local _, ensure_err = funcs.call(THREADS, { method = "ensure", attachment = attachment })
    if ensure_err then return nil, ensure_err end
    if not creating then
        local _, pending = funcs.call(THREADS, { method = "catch_up", attachment = attachment })
        if pending then return nil, pending end
        local found, err = storage.with_db(function(db: storage.DB): (types.Entry?, error?)
            return worklog_repo.get(db, position, request.id)
        end)
        if err or not found then return nil, err end
        prior, item_id = found, found.item_id
    end
    local view, read_err = handle:get({ board_id = position.board_id, item = { id = item_id } })
    if read_err or not view then return nil, read_err end
    local item = view.item
    if item.life ~= "live" then return nil, input.missing() end
    local schema_view, schema_err = handle:get_schema({ board_id = position.board_id })
    if schema_err or not schema_view then return nil, schema_err end
    if context.generation ~= view.generation or context.generation ~= schema_view.generation then
        return nil, item_changed()
    end
    local unrestricted = schema_view.declaration.visibility == nil
    local subject = facts.subject(item.id)
    local today, cutoff = dates.dates(time.now())

    local digest: string? = nil
    local key: string? = nil
    if creating then
        local hash_err: error?
        digest, hash_err = canonical_json.hash(input.fingerprint_input(request))
        if hash_err or not digest then return nil, hash_err end
        key = "create/" .. external_part(person) .. "/" .. external_part(request.key)
        local existing, receipt_err = replay(attachment, key, digest)
        if receipt_err or existing then return existing, receipt_err end
    end

    local found, head_err = funcs.call(THREADS, { method = "find", attachment = attachment, subject = subject })
    if head_err or not found then return nil, head_err end
    local head = found :: Head
    -- Core reads the thread head and subject separately. Sample catch-up after both reads.
    local _, catch_err = funcs.call(THREADS, { method = "catch_up", attachment = attachment })
    if catch_err then return nil, catch_err end

    local original = item.values[estimate.ORIGINAL]
    local total, total_err = storage.with_db(function(db: storage.DB): (aggregate_repo.Total?, error?)
        return storage.with_tx(db, function(tx: storage.Transaction): (aggregate_repo.Total?, error?)
            local _, fence_err = attachment_repo.fence(tx, position)
            if fence_err then return nil, fence_err end
            local active, active_err = item_repo.active(tx, attachment, item.id)
            if active_err then return nil, active_err end
            if not active then
                -- Recheck Work under the fence before opening a new Time ledger.
                local current, read_err = handle:get({ board_id = position.board_id, item = { id = item.id } })
                if not current then return nil, read_err end
                if current.item.life ~= "live" then return nil, input.missing() end
                if current.generation ~= view.generation or current.item.updated_seq ~= item.updated_seq then
                    return nil, item_changed()
                end
            end
            local _, item_err = item_repo.set_estimate(tx, attachment, item.id, original, item.updated_seq)
            if item_err then return nil, item_err end
            if prior then
                local found, entry_err = worklog_repo.get(tx, position, request.id)
                if entry_err or not found then return nil, entry_err end
                prior = found
            end
            return aggregate_repo.total(tx, attachment, item.id)
        end)
    end)
    local latest, latest_err = funcs.call(THREADS, { method = "find", attachment = attachment, subject = subject })
    if latest_err or not latest then return nil, latest_err end
    if (latest :: Head).subject_version ~= head.subject_version then
        if key and digest then
            local existing, receipt_err = replay(attachment, key, digest)
            if receipt_err or existing then return existing, receipt_err end
        end
        return nil, item_changed()
    end
    if total_err or not total then return nil, total_err end
    if prior then
        if not context.access.admin and person ~= prior.person_id then
            return nil, problem(errors.PERMISSION_DENIED, "worklog_author_required", "Only the author or a board ADMIN can change this worklog")
        end
        if prior.version ~= request.expected_version then
            return nil, problem(errors.CONFLICT, "worklog_version_conflict", "Worklog version has changed")
        end
        if prior.work_date < cutoff then return nil, input.missing() end
    end

    local settings = config.effective(context.config or {})
    if creating and not config.accepts_item(settings, item.type) then
        return nil, problem(errors.INVALID, "worklog_type_disabled", "This item type does not accept worklogs")
    end
    local entry: types.Entry = {
        id = prior and prior.id or (uuid.v7()), item_id = item.id,
        person_id = prior and prior.person_id or person, version = prior and prior.version + 1 or 1,
        minutes = prior and prior.minutes or 0, work_date = prior and prior.work_date or request.work_date,
        note = prior and prior.note, sprint_id = prior and prior.sprint_id,
    }
    if operation ~= "delete" then
        if request.minutes then
            local minutes, round_err = rounding.round(request.minutes, settings.rounding_minutes)
            if round_err or not minutes then return nil, round_err end
            entry.minutes = minutes
        end
        if creating or (request.work_date and request.work_date ~= entry.work_date) then
            local date_err = dates.accept_date(request.work_date, today, cutoff)
            if date_err then return nil, date_err end
            local sprint, sprint_err = sprint_reference.resolve(position.board_id, item.id, request.work_date, entry.sprint_id)
            if sprint_err then return nil, sprint_err end
            entry.work_date, entry.sprint_id = request.work_date, sprint
        end
        if request.note ~= nil then entry.note = request.note end
    end

    if key and digest then
        local existing, receipt_err = replay(attachment, key, digest)
        if receipt_err or existing then return existing, receipt_err end
    end
    local removed = operation == "delete"
    local next_minutes, sum_err = estimate.add(total.minutes - (prior and prior.minutes or 0), removed and 0 or entry.minutes)
    if sum_err or not next_minutes then
        return nil, problem(errors.INVALID, "worklog_minutes_invalid", "Total minutes exceed the supported integer range")
    end
    local count = total.entry_count + (creating and 1 or (removed and -1 or 0))
    local crossed = unrestricted and not estimate.over(total.minutes, total.entry_count, original)
        and estimate.over(next_minutes, count, original)
    local event_type = creating and facts.CREATED or (removed and facts.DELETED or facts.EDITED)
    local body = creating and facts.created(entry, digest :: string, today)
        or (removed and facts.deleted(prior :: types.Entry) or facts.edited(entry))
    local external = { external_source = "kickside.work.time", external_id = key or (uuid.v7()) }
    local signal = { board_id = position.board_id, change_kind = operation }
    local events: { unknown } = {
        { type = event_type, role = "system", subject = subject, body = body, external = external },
        { type = CHANGED, role = "system", body = signal, external = external },
    }
    if crossed then events[#events + 1] = { type = OVER, role = "system", body = signal, external = external } end
    local result, append_err = funcs.call(THREADS, { method = "append", attachment = attachment, subject = subject,
        version = head.subject_version, events = events })
    local duplicate = result and (result :: Appended).duplicates > 0
    if key and digest and (duplicate or (append_err and append_err:kind() == errors.CONFLICT)) then
        local existing, receipt_err = replay(attachment, key, digest)
        if receipt_err or existing then return existing, receipt_err end
        if duplicate then
            return nil, problem(errors.CONFLICT, "worklog_receipt_missing", "Worklog creation receipt is unavailable")
        end
    end
    if append_err and append_err:kind() == errors.CONFLICT and (append_err:details() or {}).reason == "version_mismatch" then
        return nil, item_changed()
    end
    if append_err or not result then return nil, append_err end
    local _, projection_err = funcs.call(THREADS, { method = "catch_up", attachment = attachment, target = (result :: Appended).max_seq })
    if projection_err then return nil, projection_err end
    local output: types.Result = { id = entry.id, version = entry.version }
    if creating then output.replayed = false end
    return output, nil
end

return {
    create = function(raw: unknown): (types.Result?, error?) return run(raw, "create") end,
    edit = function(raw: unknown): (types.Result?, error?) return run(raw, "edit") end,
    delete = function(raw: unknown): (types.Result?, error?) return run(raw, "delete") end,
}
