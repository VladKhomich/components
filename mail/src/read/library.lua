-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local events = require("events")
local types = require("types")
local security = require("security")
local client = require("client")
local database = require("database")
local resource = require("resource")
local originals_reader = require("originals")
local library_reader = require("library_reader")
local history = require("history")
local history_repo = require("history_repo")
local thread_events = require("thread_events")
local keyset = require("keyset")
local asset_refs = require("asset_refs")
local content = require("content")
local contract = require("contract")
local component_types = require("component_types")
local component_envelope = require("component_envelope")
local error_envelope = require("error_envelope")

local live = require("live")
local live_repo = require("live_repo")

local usage = require("usage")

local M = {}
local function summary(db: database.Executor, dialect: string, declarations: {types.LibraryDeclaration},
    originals: types.OriginalMap, filter: types.ResourceFilter, after: types.ResourceKey?, limit: integer): (types.LibraryPage?, error?)
    local page, err = library_reader.summary_page(db, dialect, declarations, filter, after, limit)
    if err then return nil, err end
    local usage_err = usage.summaries(db, page.items, originals)
    if usage_err then return nil, usage_err end
    return page, nil
end

local function lookup_in(ex: database.Executor, key: types.ResourceKey, declared: types.Original?): (types.Resource?, error?)
    local item, read_err = library_reader.get(ex, key)
    if read_err then return nil, read_err end
    if item and item.state ~= "original" then return item, resource.match_origin(item, declared) end
    if not declared then
        return nil, resource.error(errors.NOT_FOUND, "mail_resource_not_found", "Mail library resource was not found", key)
    end
    if item then
        declared.resource.revision, declared.resource.seq = item.revision, item.seq
    else
        local position, err = library_reader.subject_position(ex, key)
        if err then return nil, err end
        declared.resource.revision, declared.resource.seq = position.revision, position.seq
    end
    return declared.resource, nil
end

function M.lookup(key: types.ResourceKey): (types.Resource?, error?, types.Original?)
    local bad_key = resource.check_key(key)
    if bad_key then return nil, bad_key end
    local originals, err = originals_reader.list()
    if err then return nil, err end
    local declared = originals[resource.subject(key)]
    local item, read_err = database.with_db(function(ex: database.Executor): (types.Resource?, error?)
        return lookup_in(ex, key, declared)
    end)
    if read_err then return nil, read_err, declared end
    if item and item.state == "original" and item.revision == 0 then
        local opened, open_err = thread_events.open()
        if open_err then return nil, open_err, declared end
        local position, position_err = thread_events.head(opened :: types.LibraryThreads, resource.subject(key))
        if position_err then return nil, position_err, declared end
        item.revision = position.subject_version or 0
    end
    return (item :: unknown) :: types.Resource?, nil, declared
end

local function summary_page(filter: types.ResourceFilter, after: types.ResourceKey?, limit: integer): (types.LibraryPage?, error?)
    local originals, err = originals_reader.list()
    if err then return nil, err end
    local declarations: {types.LibraryDeclaration} = {}
    local wanted: {[string]: boolean}?
    if filter.names then
        wanted = {}
        for _, name in ipairs(filter.names :: {string}) do (wanted :: {[string]: boolean})[name] = true end
    end
    for _, declared in pairs(originals) do
        local item = declared.resource
        local selected = (not filter.kind or item.kind == filter.kind) and (not filter.base or item.base == filter.base)
            and (not wanted or wanted[item.name] == true)
            and resource.matches(item, filter.q and filter.q:lower())
        declarations[#declarations + 1] = {kind = item.kind, name = item.name, base = item.base, selected = selected and 1 or 0}
    end
    return database.with_db(function(db: database.DB, dialect: string): (types.LibraryPage?, error?)
        local mark, mark_err = live_repo.get(db)
        if mark_err then return nil, mark_err end
        local page, read_err = summary(db, dialect, declarations, originals :: types.OriginalMap, filter, after, limit)
        if read_err then return nil, read_err end
        for _, row in ipairs(page.items) do
            local original = originals[resource.subject(row)]
            if row.state == "original" then
                local item = original.resource
                row.title, row.description, row.origin = item.title, item.description, item.origin
                row.origin_label, row.asset = item.origin_label, item.asset
            else
                local origin_err = resource.match_origin((row :: unknown) :: types.Resource, original)
                if origin_err then return nil, origin_err end
            end
        end
        page.library_seq = mark.projected_seq
        return page, nil
    end)
end

function M.resources(filter: types.ResourceFilter, originals: types.OriginalMap?): ({types.Resource}?, error?)
    local q = filter.q and filter.q:lower()
    local declarations = originals
    if not declarations then
        local err
        declarations, err = originals_reader.list()
        if err then return nil, err end
    end
    local catalog = declarations :: types.OriginalMap
    return database.with_db(function(db: database.DB): ({types.Resource}?, error?)
        local stored_only = filter.state == "created" or filter.state == "customized"
        local rows, read_err = library_reader.rows(db, stored_only and filter or {kind = filter.kind})
        if read_err then return nil, read_err end
        if stored_only then
            local selected: {types.Resource} = {}
            for _, row in ipairs(rows) do
                local origin_err = resource.match_origin(row, catalog[resource.subject(row)])
                if origin_err then return nil, origin_err end
                if resource.matches(row, q) then selected[#selected + 1] = row end
            end
            return selected, nil
        end
        local items, merge_err = resource.merge(rows :: {types.Resource}, catalog)
        if merge_err then return nil, merge_err end
        local selected = {}
        for _, item in pairs(items) do
            if (not filter.kind or item.kind == filter.kind) and (not filter.state or item.state == filter.state)
                and (not filter.base or item.base == filter.base) and resource.matches(item, q) then
                selected[#selected + 1] = item
            end
        end
        table.sort(selected, function(a, b) return resource.subject(a) < resource.subject(b) end)
        return selected, nil
    end)
end

local function require_access(mask: integer, mode: string): error?
    local denied = client.require_library()
    if denied then return denied end
    local definition, definition_err = contract.get("kickside.component:component_service")
    if definition_err then return definition_err end
    local service, open_err = definition:open()
    if open_err then return open_err end
    local result, call_err = (service :: types.ComponentAccessContract):get_access_context({
        component_id = content.library_component_id(), access_mask = mask, include_context = false,
    })
    if call_err then return component_envelope.call_error(call_err, "get_access_context") end
    local err = component_envelope.error_of(result, "get_access_context")
    if err and err:kind() == errors.PERMISSION_DENIED then
        return error_envelope.wrap(err, "Mail library component " .. mode:upper() .. " access is required",
            {code = mode == "read" and "mail_library_read_denied" or "mail_library_write_denied"})
    end
    return err
end

function M.require_read(): error?
    return require_access(component_types.ACCESS.READ, "read")
end

function M.author(): (string?, error?)
    local actor, err = security.actor()
    if err then return nil, err end
    if not actor then
        return nil, resource.error(errors.PERMISSION_DENIED, "mail_library_denied", "A principal must edit the mail library")
    end
    return actor:id(), nil
end

function M.require_write(): error?
    return require_access(component_types.ACCESS.WRITE, "write")
end

local function fence(ex: database.Executor, snapshot_seq: integer?): error?
    local mark, err = live_repo.get(ex)
    if err then return err end
    return live.fence(mark.template_seq :: integer, snapshot_seq)
end

-- A stale caller only wakes this runtime. Publication uses the service's own
-- authority and reads committed data after the caller releases its DB handle.
local function notify_stale(err: error?): error?
    local details = err and err:details()
    if details and details.code == "mail_library_publishing" and details.published ~= details.template_seq then
        local _, notify_err = events.send("kickside.mail.publication", "stale", "/library", details.template_seq)
        if notify_err then return notify_err end
    end
    return err
end

function M.require_live(): error?
    local _, err = database.with_db(function(ex: database.Executor): (boolean?, error?)
        return true, fence(ex)
    end)
    return notify_stale(err)
end

function M.live_message(name: unknown): (types.Resource?, error?, types.OriginalMap?)
    if type(name) ~= "string" or not name:find("%S") then
        return nil, resource.error(errors.INVALID, "invalid_template", "A mail template name is required")
    end
    local key = {kind = "message", name = name}
    local invalid = resource.check_key(key)
    if invalid then return nil, invalid end
    local originals, err = originals_reader.list()
    if err then return nil, err end
    local selected, select_err = database.with_db(function(ex: database.Executor): (types.Resource?, error?)
        local before, mark_err = live_repo.get(ex)
        if mark_err then return nil, mark_err end
        local item, lookup_err = lookup_in(ex, key, originals[resource.subject(key)])
        if lookup_err then
            if errors.is(lookup_err, errors.NOT_FOUND) then
                return nil, resource.error(errors.NOT_FOUND, "template_not_found", "Mail template is not declared: " .. name)
            end
            return nil, lookup_err
        end
        if item.archived then
            return nil, resource.error(errors.NOT_FOUND, "mail_template_archived", "This mail template is archived", item)
        end
        local fenced = fence(ex, before.template_seq :: integer)
        if fenced then return nil, fenced end
        return item, nil
    end)
    return selected, notify_stale(select_err), originals
end

function M.get(input: types.ResourceKey): (types.Resource?, error?)
    local denied = M.require_read()
    if denied then return nil, denied end
    local found, err, declared = M.lookup(input)
    if err then return nil, err end
    local item = found :: types.Resource
    if declared and item.kind ~= "asset" then
        local source = declared.resource
        item.original = {html = source.html, text = source.text, subject = source.subject,
            base = source.base, schema = source.schema, samples = source.samples}
    end
    local used_by, usage_err = usage.used_by(item)
    if usage_err then return nil, usage_err end
    item.used_by = used_by
    return item, nil
end

function M.asset_content(input: types.LibraryAssetRequest): (types.AssetContent?, error?)
    local denied = M.require_read()
    if denied then return nil, denied end
    if type(input) ~= "table" then
        return nil, resource.error(errors.INVALID, "invalid_mail_asset", "Provide an asset name")
    end
    local key = {kind = "asset", name = input.name}
    local found, err, declared = M.lookup(key)
    if err then return nil, err end
    local item = found :: types.Resource
    local revision = input.revision
    if revision == 0 and declared then
        item = declared.resource
    elseif revision ~= nil and revision ~= item.revision then
        local seq, seq_err = database.with_db(function(ex: database.Executor): (integer?, error?)
            return history_repo.sequence(ex, key, revision)
        end)
        if seq_err then return nil, seq_err end
        if not seq then
            return nil, resource.error(errors.NOT_FOUND, "mail_revision_pruned", "Mail library revision is unavailable", key)
        end
        local previous, revision_err = history.restore_source(key, seq)
        if revision_err then return nil, revision_err end
        item = previous :: types.Resource
    end
    local ref = asset_refs.reference(item, asset_refs.cid(item.name))
    local file, read_err = content.asset_file(ref, true)
    if read_err then return nil, read_err end
    local part = file :: types.AssetPart
    return {revision = revision or item.revision, content_type = part.content_type, bytes = part.content :: string}, nil
end

function M.page(input: types.LibraryPageRequest): (types.LibraryPage?, error?)
    local denied = M.require_read()
    if denied then return nil, denied end
    local invalid = resource.check_filter(input)
    if invalid then return nil, invalid end
    local limit, cursor, page_err = keyset.args(input)
    if page_err then return nil, page_err end
    local after: types.ResourceKey?
    if cursor then
        local kind, name = cursor:match("^([a-z]+)/([a-z0-9][a-z0-9_%-]*)$")
        if not kind or not name then
            return nil, resource.error(errors.INVALID, "invalid_mail_filter", "Use the next cursor from a library page")
        end
        after = {kind = kind, name = name}
        if resource.check_key(after) then
            return nil, resource.error(errors.INVALID, "invalid_mail_filter", "Use the next cursor from a library page")
        end
    end
    local page, err = summary_page(input, after, limit :: integer)
    if err then return nil, err end
    local names: {string} = {}
    local api: types.LibraryThreads?
    for _, row in ipairs(page.items) do
        if row.state == "original" and row.revision == 0 then
            if not api then
                local open_err
                api, open_err = thread_events.open()
                if open_err then return nil, open_err end
            end
            local pos, position_err = thread_events.head(api :: types.LibraryThreads, resource.subject(row))
            if position_err then return nil, position_err end
            row.revision = pos.subject_version or 0
        end
        if row.kind == "message" then names[#names + 1] = row.name end
    end
    local usage_err = usage.add_recent_sources(page.items :: {types.LibraryListRow}, names)
    if usage_err then return nil, usage_err end
    return page, nil
end

return M
