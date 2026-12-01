-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local autoinit = require("autoinit")
local registry = require("registry")
local templates = require("templates")
local fixtures = require("fixtures")
local api_fixtures = require("api_fixtures")
local jet = require("jet")
local publication_cases = require("publication_cases")
local resource_cases = require("resource_cases")
local history_cases = require("history_cases")

local THREAD = autoinit.component_id(autoinit.SYSTEM_SCOPE_KEY, "kickside.mail.library")

local HTML = "kickside.mail.views:templates"
local TEXT = "kickside.mail.views:text_templates"
local OWNER = jet.owner

local function review(draft, executor)
    draft.message = draft.message or "notice"
    local result = assert(fixtures.call(executor, "preview", draft))
    return assert(result.preview_id, result.errors[1] and result.errors[1].message)
end

local function call(method, input)
    if method == "create" then
        input.preview_id = review({message = input.kind == "message" and input.name or "notice", create = input})
    end
    local result, err = fixtures.call(nil, method, input)
    if type(result) == "table" and method ~= "get" then fixtures.await_live(result.seq) end
    return result, err
end

local function candidate(kind, name, html, text)
    return {
        kind = kind, name = name, title = name, description = "",
        html = html, text = text, schema = {type = "object", properties = {}}, samples = {},
    }
end

local function value(set_id, name, data)
    local set = assert(templates.get(set_id))
    local result, err = set:render(name, data or {})
    set:release()
    return result, err
end

local function discard_overlay(items)
    local names = {}
    for _, item in ipairs(items) do
        names[jet.name(item)] = true
        if item.kind == "message" then names[jet.name(item, "subject")] = true end
    end
    local overlay = assert(registry.overlay(OWNER))
    local changes = overlay:changes()
    for _, entry in ipairs(assert(overlay:entries())) do
        if names[entry.meta.name] or entry.id == "kickside.mail.projection:marker" then assert(changes:delete(entry.id)) end
    end
    assert(changes:apply())
end

return {run = test.run_cases(function()
    test.describe("Mail library", function()
        local owned
        local state = {}
        test.before_each(function()
            owned, state.originals = {}, {}
        end)
        local function own(item)
            owned[#owned + 1] = {kind = item.kind, name = item.name}
            return item
        end
        state.capture_configured = false
        local function clear_publication_fault()
            local fault = state.publication_fault
            if not fault then return end
            local snapshot = assert(fault.owner and registry.overlay(fault.owner) or registry.snapshot())
            local changes = snapshot:changes()
            assert(changes:delete(fault.id))
            assert(changes:apply())
            state.publication_fault = nil
        end
        local function restore_originals()
            if #state.originals == 0 then return end
            local changes = assert(registry.snapshot()):changes()
            for _, original in ipairs(state.originals) do assert(changes:update(original)) end
            assert(changes:apply())
            state.originals = {}
        end
        test.after_each(function()
            restore_originals()
            if state.stop_retention then
                state.stop_retention()
                state.stop_retention = nil
            end
            clear_publication_fault()
            if state.resume_projection then state.resume_projection() end
            if state.capture_configured then
                api_fixtures.settings("", "")
                state.capture_configured = false
            end
            fixtures.remove(owned)
        end)
        local function publication_fault(entry, owner)
            local snapshot = assert(owner and registry.overlay(owner) or registry.snapshot())
            local changes = snapshot:changes()
            assert(changes:create(entry))
            assert(changes:apply())
            state.publication_fault = {id = entry.id, owner = owner}
        end

        local cases = {
            test = test,
            HTML = HTML,
            OWNER = OWNER,
            state = state,
            own = own,
            publication_fault = publication_fault,
            clear_publication_fault = clear_publication_fault,
            restore_originals = restore_originals,
            review = review,
            call = call,
            candidate = candidate,
            value = value,
            TEXT = TEXT,
            discard_overlay = discard_overlay,
            THREAD = THREAD,
        }
        publication_cases.register(cases)
        resource_cases.register(cases)
        history_cases.register(cases)

    end)
end)}
