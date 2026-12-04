-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board = require("board")
local canonical = require("canonical")
local component = require("component")
local db = require("db")
local envelope = require("envelope")
local funcs = require("funcs")
local hash = require("hash")
local presets = require("presets")
local repo = require("repo")
local requests = require("requests")
local security = require("security")
local time = require("time")
local types = require("types")
local uuid = require("uuid")
local work = require("work")
local M = {}
local THREADS = "kickside.work.templates.command:threads"

local function problem(kind: string, code: string, message: string): error
    return errors.new({ kind = kind, message = message, details = { code = code } })
end

local function inactive(): error
    return problem(errors.NOT_FOUND, "plugin_inactive", "Work Templates is inactive on this board")
end

local function sourced(err: error, code: string): error
    local details = err:details()
    if details and type(details.code) == "string" then return err end
    return envelope.wrap(err, "Work Templates", { code = code })
end

local function preset_size(preset: types.Preset): error?
    local encoded, err = canonical.encode(preset)
    if err then return sourced(err, "template_preset_encoding_failed") end
    if not encoded then return problem(errors.INTERNAL, "template_preset_encoding_failed", "Preset encoder returned no value") end
    if #encoded > 65536 then
        return problem(errors.INVALID, "template_preset_too_large", "template preset exceeds 65536 bytes")
    end
    return nil
end

local function version(input: types.Pinned): (types.Version?, string?, error?)
    local attachment: string?
    local found, err = db.with_db(function(handle)
        local aerr: error?
        attachment, aerr = repo.attachment(handle, input.board_id)
        if aerr or not attachment then return nil, aerr or inactive() end
        return repo.version(handle, attachment, input.template_id, input.version)
    end)
    if err then return nil, nil, sourced(err, "template_catalog_read_failed") end
    if found and found.archived > 0 then
        local boundary, boundary_err = funcs.call(THREADS, { attachment = attachment, boundary = true })
        if boundary_err then return nil, nil, sourced(boundary_err, "template_boundary_read_failed") end
        if found.archived <= (boundary :: integer) then found = nil end
    end
    if not found then
        return nil, nil, problem(errors.NOT_FOUND, "template_version_not_found", "template version is unavailable on this board")
    end
    return found, attachment, nil
end

function M.publish(input: types.Publish): (types.Record?, error?)
    local mask, admission = component.validate_access(input.board_id, component.ACCESS.ADMIN)
    if admission then return nil, sourced(admission, "template_board_access_failed") end
    local client, client_err = board.board()
    if client_err or not client then return nil, client_err end
    local request = { board_id = input.board_id }
    local schema, err
    if (mask & component.ACCESS.READ) ~= 0 then
        schema, err = client:get_schema(request)
    else
        schema, err = client:schema_options(request)
    end
    if err then return nil, err end
    local generation = schema and schema.generation
    if not generation or generation < 1 then
        return nil, problem(errors.UNAVAILABLE, "template_generation_unavailable", "Work returned no schema generation")
    end
    local record: types.Record = { template_id = input.template_id, version = uuid.v4(), title = input.title,
        description = input.description, schema_generation = generation, preset = input.preset,
        override_fields = input.override_fields or {} }
    local size_err = preset_size(record.preset)
    if size_err then return nil, size_err end
    local attachment, read_err = db.with_db(function(handle) return repo.attachment(handle, input.board_id) end)
    if read_err or not attachment then return nil, read_err or inactive() end
    local external_id: string?
    if input.key then
        local actor = security.actor()
        if not actor then return nil, problem(errors.PERMISSION_DENIED, "access_denied", "authentication required") end
        local key_err: error?
        external_id, key_err = canonical.hash({ actor:id(), input.key })
        if key_err then return nil, key_err end
    end
    local published, append_err = funcs.call(THREADS, { attachment = attachment, record = record, external_id = external_id,
        event = "kickside.work.templates.events:template.published" })
    if append_err then return nil, append_err end
    return published :: types.Record?, nil
end

function M.archive(input: types.Pinned): (types.Archive?, error?)
    local _, admission = component.validate_access(input.board_id, component.ACCESS.ADMIN)
    if admission then return nil, sourced(admission, "template_board_access_failed") end
    local selected, attachment, err = version(input)
    if err or not selected then return nil, err end
    if selected.archived == 0 then
        local _, archive_err = funcs.call(THREADS, { attachment = attachment, record = selected.record,
            event = "kickside.work.templates.events:template.archived" })
        if archive_err then return nil, archive_err end
    end
    return { template_id = input.template_id, version = input.version, archived = true }, nil
end

local function unavailable(): error
    return problem(errors.CONFLICT, "template_replay_unavailable", "the request has no retained Work receipt")
end

function M.instantiate(input: types.Instantiate, channel: string, replay_only: boolean?, trace: work.TraceContext?): (work.ApplyResult?, error?)
    local actor = security.actor()
    if not actor then return nil, problem(errors.PERMISSION_DENIED, "access_denied", "authentication required") end
    local _, admission = component.validate_access(input.board_id, component.ACCESS.WRITE)
    if admission then return nil, sourced(admission, "template_board_access_failed") end
    local client, client_err = board.board()
    if client_err then return nil, sourced(client_err, "template_work_open_failed") end
    if not client then return nil, problem(errors.INTERNAL, "template_work_open_failed", "Work returned no board client") end
    local actor_id, board_id = actor:id(), input.board_id
    local key, key_err = hash.sha256("work-templates/" .. channel .. "/" .. input.key)
    if key_err then return nil, sourced(key_err, "template_request_key_failed") end
    if not key then return nil, problem(errors.INTERNAL, "template_request_key_failed", "Request key hash returned no value") end
    local digest, digest_err = canonical.hash(input.overrides or {})
    if digest_err then return nil, sourced(digest_err, "template_override_encoding_failed") end
    local origin = { template_id = input.template_id, version = input.version, overrides_hash = digest, request_key = key }
    local function stored()
        local result, err = db.with_db(function(handle) return requests.get(handle, board_id, actor_id, key) end)
        return result, err and sourced(err, "template_request_read_failed")
    end
    local function check(request: work.ApplyRequest): error?
        local pinned = request.origin
        if not pinned then
            return problem(errors.INTERNAL, "template_request_invalid", "Stored template request has no origin")
        end
        if pinned.template_id ~= origin.template_id or pinned.version ~= origin.version or pinned.overrides_hash ~= origin.overrides_hash then
            return problem(errors.CONFLICT, "idempotency_conflict", "idempotency key reused with a different request")
        end
        return nil
    end
    local previous, err = stored()
    if err then return nil, err end
    local request: work.ApplyRequest? = previous and previous.request
    if request then
        local mismatch = check(request)
        if mismatch then return nil, mismatch end
    elseif replay_only then
        return nil, unavailable()
    end
    local lease: integer?
    if not previous or previous.released then
        local selected, _, version_err = version(input)
        if version_err or not selected then return nil, version_err end
        if selected.archived > 0 then
            return nil, problem(errors.CONFLICT, "template_archived", "template version is archived; pin an active version")
        end
        local encoded = previous and previous.encoded
        if not request then
            local preset, merge_err = presets.merge(selected, input.overrides)
            if merge_err or not preset then return nil, merge_err end
            local size_err = preset_size(preset)
            if size_err then return nil, size_err end
            request = { board_id = board_id, mode = "atomic", ops = { preset :: work.Op }, key = key,
                expected_generation = selected.record.schema_generation, source = "work-templates", origin = origin, trace_context = trace }
            local encode_err: error?
            encoded, encode_err = canonical.encode(request)
            if encode_err then return nil, sourced(encode_err, "template_request_encoding_failed") end
        end
        if not encoded then
            return nil, problem(errors.INTERNAL, "template_request_encoding_failed", "Request encoder returned no value")
        end
        local now = time.now():unix_nano() // 1000000
        local claimed, claim_err = db.with_db(function(handle) return requests.claim(handle, board_id, actor_id, key, encoded, now) end)
        if claim_err then return nil, sourced(claim_err, "template_request_claim_failed") end
        if claimed then
            lease = now
        else
            previous, err = stored()
            if err or not previous then return nil, err or unavailable() end
            request = previous.request
            local mismatch = check(request)
            if mismatch then return nil, mismatch end
        end
    end
    if not request then return nil, unavailable() end
    request.replay_only = lease == nil or nil
    local result, apply_err = client:apply(request)
    local code = apply_err and (apply_err:details() or {}).code
    if code == "replay_unavailable" then return nil, unavailable() end
    if lease and apply_err and apply_err:retryable() then
        -- Work can fail while waiting for a committed write to project.
        request.replay_only = true
        local receipt, receipt_err = client:apply(request)
        if receipt_err and (receipt_err:details() or {}).code == "replay_unavailable" then
            local _, release_err = db.with_db(function(handle) return requests.release(handle, board_id, actor_id, key, lease) end)
            if release_err then
                local failure = envelope.wrap_secondary(release_err, apply_err, "Release template claim")
                return nil, sourced(failure, "template_request_release_failed")
            end
        elseif receipt_err then
            local failure = envelope.wrap(apply_err, "Verify Work receipt", { receipt_error = envelope.encode(receipt_err) })
            return nil, sourced(failure, "template_apply_failed")
        else
            result = receipt
        end
    elseif lease and ((result and not result.applied) or code == "generation_changed") then
        local _, forget_err = db.with_db(function(handle) return requests.refused(handle, board_id, actor_id, key, lease) end)
        if forget_err then return nil, sourced(forget_err, "template_request_release_failed") end
    end
    if result and result.seq and result.applied then
        local _, save_err = db.with_db(function(handle) return requests.complete(handle, board_id, actor_id, key, result.seq :: integer) end)
        if save_err then return nil, sourced(save_err, "template_request_complete_failed") end
    end
    if apply_err then return nil, sourced(apply_err, "template_apply_failed") end
    local outcome = result and result.outcomes[1]
    if not result or not outcome then
        return nil, problem(errors.INTERNAL, "template_apply_missing", "Work returned no template apply outcome")
    end
    if outcome.status ~= "applied" and outcome.status ~= "unchanged" then
        local failure = outcome.error
        if failure then
            return nil, sourced(errors.new({ kind = failure.kind, message = failure.message, retryable = failure.retryable,
                details = failure.details }), "template_apply_refused")
        end
        local finding = outcome.findings and outcome.findings[1]
        local kind = outcome.status == "denied" and errors.PERMISSION_DENIED or outcome.status == "conflict" and errors.CONFLICT
            or outcome.status == "unavailable" and errors.UNAVAILABLE or errors.INVALID
        return nil, errors.new({ kind = kind, message = finding and finding.message or "item command refused",
            details = { code = finding and finding.code or "command_refused", findings = outcome.findings } })
    end
    if not outcome.item then
        return nil, problem(errors.INTERNAL, "template_apply_missing", "Work returned no item id for the template request")
    end
    return result, nil
end

-- attach records the board's Templates attachment.
function M.attach(board_id: string, attachment_id: string): (boolean?, error?)
    return db.with_db(function(handle) return repo.attach(handle, board_id, attachment_id) end)
end

-- detach closes the attachment's catalog to new work.
function M.detach(attachment_id: string): (boolean?, error?)
    return db.with_db(function(handle) return repo.detach(handle, attachment_id) end)
end

-- remove deletes a torn-down attachment's catalog in one transaction.
function M.remove(attachment_id: string): ({ success: boolean }?, error?)
    return db.with_db(function(handle)
        return db.with_tx(handle, function(tx)
            local _, err = repo.detach(tx, attachment_id)
            if err then return nil, err end
            local _, delete_err = repo.delete(tx, attachment_id)
            if delete_err then return nil, delete_err end
            return { success = true }, nil
        end)
    end)
end

return M
