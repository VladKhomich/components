-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local storage = require("storage")
local ctx = require("ctx")
local domain = require("domain")
local types = require("types")
local database = require("database")
local codec = require("codec")
local repository = require("repository")
local plugins = require("plugins")
local threads = require("threads")
local append = require("append")
local values = require("values")

local M = {}
M.PLUGIN = "kickside.work.templates:plugin"
M.CONTRACT = "kickside.work.templates:templates"
local CAPACITY = 128
local PAGE = 500
local ATTACHMENTS = 32

function M.problem(kind: string, code: string, message: string): error
    return errors.new({ kind = kind, message = message, retryable = false, details = { code = code } })
end

-- The board schema supplies active intent. Lifecycle readiness additionally
-- ensures the attachment thread exists before we use it as a catalog owner.
function M.attachment(db: storage.Executor, board_id: string): (string?, error?)
    local row, err = plugins.active(db, board_id, M.PLUGIN)
    if err then return nil, err end
    if not row then return nil, M.problem(errors.NOT_FOUND, "plugin_inactive", "Work Templates is inactive on this board") end
    if row.lifecycle.state ~= "ready" then
        return nil, errors.new({ kind = errors.UNAVAILABLE, message = "Work Templates attachment is not ready",
            retryable = row.lifecycle.state == "pending", details = { code = "template_attachment_unavailable" } })
    end
    return row.attachment_id, nil
end

local function decode(row: domain.Row): (types.Version?, error?)
    local record, err = codec.stored(row.record, nil :: types.Record?)
    if err or not record then return nil, err end
    local identities, ierr = codec.stored(row.field_identities, nil :: { [string]: string }?)
    if ierr or not identities then return nil, ierr end
    local identity, terr = codec.need(row, "type_identity")
    if terr or not identity then return nil, terr end
    return { record = record, field_identities = identities, type_identity = identity, archived = codec.int(row.archived) :: integer }, nil
end

function M.get(db: storage.Executor, attachment: string, template: string, version: string): (types.Version?, error?)
    local row, err = repository.version(db, attachment, template, version)
    if err then return nil, err end
    if row then
        local decoded, decode_err = decode(row)
        if decode_err or not decoded then return nil, decode_err end
        if decoded.archived == 0 then return decoded, nil end
        local boundary, boundary_err = threads.prune_boundary(attachment)
        if boundary_err or not boundary then return nil, boundary_err end
        if decoded.archived > boundary then return decoded, nil end
    end
    return nil, M.problem(errors.NOT_FOUND, "template_version_not_found", "template version is unavailable on this board")
end

function M.active(db: storage.Executor, attachment: string): ({ types.Version }?, error?)
    local rows, err = repository.active(db, attachment, CAPACITY)
    if err then return nil, err end
    local result: { types.Version } = {}
    for _, row in ipairs(rows or {}) do
        local version, derr = decode(row :: domain.Row)
        if derr or not version then return nil, derr end
        result[#result + 1] = version
    end
    return result, nil
end

local function fact(tx: storage.Transaction, attachment: string, event: string, record: types.Record): (integer?, error?)
    local result, err = append.append_tx(tx, { thread_id = attachment, events = { { event_type = event,
        payload = { template_id = record.template_id, version = record.version, schema_generation = record.schema_generation } } } })
    if err then return nil, err end
    local committed = result and result.events[1]
    if not committed then
        return nil, M.problem(errors.INTERNAL, "template_fact_missing", "template append returned no event sequence")
    end
    return committed.seq, nil
end

function M.publish(attachment: string, version: types.Version): (types.Record?, error?)
    return database.with_tx(function(tx: storage.Transaction): (types.Record?, error?)
        local record = version.record
        -- The native append locks the attachment before checking the quota.
        local _, err = fact(tx, attachment, "kickside.work.templates:template.published", record)
        if err then return nil, err end
        local full, quota_err = repository.full(tx, attachment, CAPACITY)
        if quota_err then return nil, quota_err end
        if full then
            return nil, M.problem(errors.CONFLICT, "template_catalog_full", "this board retains 128 template versions")
        end
        local _, publish_err = repository.publish(tx, attachment, record.template_id, record.version,
            values.canonical(record), values.canonical(version.field_identities), version.type_identity)
        if publish_err then return nil, publish_err end
        return record, nil
    end)
end

function M.archive(attachment: string, version: types.Version): (types.Archive?, error?)
    local record = version.record
    local result = { template_id = record.template_id, version = record.version, archived = true }
    if version.archived > 0 then return result, nil end
    return database.with_tx(function(tx: storage.Transaction): (types.Archive?, error?)
        -- Claim the version before appending so concurrent archives emit one fact.
        local claimed, err = repository.archive(tx, attachment, record.template_id, record.version, 0, -1)
        if err then return nil, err end
        if not claimed then
            local current, read_err = repository.version(tx, attachment, record.template_id, record.version)
            if read_err then return nil, read_err end
            if not current then
                return nil, M.problem(errors.NOT_FOUND, "template_version_not_found", "template version is unavailable on this board")
            end
            return result, nil
        end
        local seq, append_err = fact(tx, attachment, "kickside.work.templates:template.archived", record)
        if append_err or not seq then return nil, append_err end
        local saved, save_err = repository.archive(tx, attachment, record.template_id, record.version, -1, seq)
        if save_err then return nil, save_err end
        if not saved then
            return nil, M.problem(errors.INTERNAL, "template_archive_lost", "template archive claim is missing")
        end
        return result, nil
    end)
end

function M.delete(): ({ success: boolean }?, error?)
    local id = ctx.get("component_id")
    if type(id) ~= "string" or id == "" then
        return nil, M.problem(errors.INVALID, "component_id_required", "catalog attachment id is required")
    end
    local _, err = database.with_db(function(db) return repository.delete_attachment(db, id) end)
    if err then return nil, err end
    return { success = true }, nil
end

function M.retire(input: { cursor: string? }?): ({ success: boolean, deleted: integer, needs_continue: boolean, cursor: string? }?, error?)
    local after = input and input.cursor or ""
    local attachments, err = database.with_db(function(db) return repository.archived_attachments(db, after, ATTACHMENTS) end)
    if err or not attachments then return nil, err end
    local deleted = 0
    for _, attachment in ipairs(attachments) do
        local boundary, boundary_err = threads.prune_boundary(attachment)
        if boundary_err and boundary_err:kind() ~= errors.NOT_FOUND then return nil, boundary_err end
        if boundary and boundary > 0 then
            local removed, delete_err = database.with_db(function(db)
                return repository.retire(db, attachment, boundary, PAGE - deleted)
            end)
            if delete_err or not removed then return nil, delete_err end
            deleted = deleted + removed
            if deleted == PAGE then
                return { success = true, deleted = deleted, needs_continue = true, cursor = after }, nil
            end
        end
        after = attachment
    end
    local more = #attachments == ATTACHMENTS
    return { success = true, deleted = deleted, needs_continue = more, cursor = more and after or nil }, nil
end

return M
