-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- The single evaluator (spec 2.7): requirement presence and the authored rule
-- over an item's resolved values. Readiness, release and reads all call it.
local resolve = require("resolve")
local snapshot = require("snapshot")
local types = require("types")
local domain_types = require("domain_types")

local M = {}

-- Runner calls one check binding. Errors fail closed.

-- run_check appends one check's findings over the item's view of what it
-- reads; a check that cannot run yields check_unavailable.
local function run_check(compiled: types.Compiled, item: types.Product, lineage: types.Lineage, run: domain_types.Runner?, check: types.Check,
    findings: { types.Finding }, deadline_ns: integer, previous_status: string?, proposed_status: string?): error?
    if not run then
        findings[#findings + 1] = { code = "check_unavailable", check = check.binding, message = "check runner unavailable" }
        return
    end
    local view, view_err = snapshot.values_for(compiled, item, lineage, check.reads)
    if not view then return view_err end
    local out, err = run(check.binding, { config = check.config, view = view,
        product = { product_id = item.product_id, sku = item.sku, family = item.family, level = item.level },
        previous_status = previous_status, proposed_status = proposed_status }, deadline_ns)
    if err and (err:details() or {}).code == "check_timeout" then return err end
    if err or not out then
        findings[#findings + 1] = { code = "check_unavailable", check = check.binding, message = err and tostring(err) or "check returned no findings" }
        return
    end
    for _, f in ipairs(out) do
        f.check = check.binding
        findings[#findings + 1] = f
    end
end

-- checks runs the family checks admitted at this cost ("interactive" runs
-- interactive checks; "release" runs all) and returns their view-wide findings.
function M.checks(compiled: types.Compiled, item: types.Product, lineage: types.Lineage, run: domain_types.Runner?, cost: string, deadline_ns: integer): ({ types.Finding }?, error?)
    local findings: { types.Finding } = {}
    local family = compiled.families[item.family]
    for _, check in ipairs(family and family.checks or {}) do
        if check.cost == "interactive" or cost == "release" then
            local err = run_check(compiled, item, lineage, run, check, findings, deadline_ns)
            if err then return nil, err end
        end
    end
    return findings, nil
end

-- enforced runs the family checks that enforce writes at the item's level and
-- returns their findings; any finding rejects the write.
function M.enforced(compiled: types.Compiled, item: types.Product, lineage: types.Lineage, run: domain_types.Runner?, deadline_ns: integer, previous_status: string?): ({ types.Finding }?, error?)
    local findings: { types.Finding } = {}
    local family = compiled.families[item.family]
    for _, check in ipairs(family and family.checks or {}) do
        if check.enforce and check.level == item.level then
            local err = run_check(compiled, item, lineage, run, check, findings, deadline_ns, previous_status, item.status)
            if err then return nil, err end
        end
    end
    return findings, nil
end

local function label(ctx: types.Ctx): string
    local keys: { string } = {}
    for k in pairs(ctx) do keys[#keys + 1] = k end
    table.sort(keys)
    local parts: { string } = {}
    for _, k in ipairs(keys) do parts[#parts + 1] = k .. "=" .. ctx[k] end
    return table.concat(parts, ";")
end

-- requirement returns the findings of one requirement set for an item.
function M.requirement(compiled: types.Compiled, item: types.Product, lineage: types.Lineage, req: types.Requirement,
    contexts: { types.Ctx }?): ({ types.Finding }?, error?)
    local findings: { types.Finding } = {}
    for _, ctx in ipairs(contexts or req.contexts) do
        for _, code in ipairs(req.require) do
            local attr = compiled.attributes[code]
            local r, err
            if attr then r, err = resolve.resolve(compiled, item, lineage, attr, ctx) end
            if err then return nil, err end
            if not r or r.value == nil then
                findings[#findings + 1] = { code = "missing", attribute = code, context = label(ctx) }
            end
        end
        for _, code in ipairs(req.authored) do
            local attr = compiled.attributes[code]
            local r, err
            if attr then r, err = resolve.resolve(compiled, item, lineage, attr, ctx) end
            if err then return nil, err end
            if not r or r.value == nil or r.fallback or r.state == "default" then
                findings[#findings + 1] = { code = "not_authored", attribute = code, context = label(ctx) }
            end
        end
    end
    return findings
end

-- locale_complete checks the family's applicable requirements for one locale.
-- A requirement without a locale applies in every locale.
function M.locale_complete(compiled: types.Compiled, item: types.Product, lineage: types.Lineage, locale: string): (boolean?, error?)
    local applicable = false
    local family = compiled.families[item.family]
    for _, req in ipairs(family.requirements) do
        local contexts: { types.Ctx } = {}
        for _, ctx in ipairs(req.contexts) do
            if not ctx.locale or ctx.locale == locale then contexts[#contexts + 1] = ctx end
        end
        if #contexts > 0 then
            applicable = true
            local findings, err = M.requirement(compiled, item, lineage, req, contexts)
            if not findings then return nil, err end
            if #findings > 0 then return false end
        end
    end
    return applicable
end

function M.has_interactive(family: types.Family?): boolean
    for _, check in ipairs(family and family.checks or {}) do
        if check.cost == "interactive" then return true end
    end
    return false
end

function M.interactive(compiled: types.Compiled, item: types.Product, lineage: types.Lineage, run: domain_types.Runner, deadline_ns: integer): (types.CheckFindings?, error?)
    local findings: types.CheckFindings = table.create(0, 1)
    local family = compiled.families[item.family]
    for _, check in ipairs(family and family.checks or {}) do
        if check.cost == "interactive" then
            local list = findings[check.binding] or {}
            local err = run_check(compiled, item, lineage, run, check, list, deadline_ns)
            if err then return nil, err end
            if #list > 0 then findings[check.binding] = list end
        end
    end
    return findings, nil
end

function M.stored(compiled: types.Compiled, item: types.Product, generation: integer): { types.Finding }
    local family = compiled.families[item.family]
    if not M.has_interactive(family) then return {} end
    local stamp = item.checks
    if item.check_due_seq or not stamp or stamp.generation ~= generation then return { { code = "check_pending" } } end
    local findings: { types.Finding } = {}
    local seen: { [string]: boolean } = {}
    for _, check in ipairs(family.checks) do
        if check.cost == "interactive" and not seen[check.binding] then
            seen[check.binding] = true
            for _, finding in ipairs(stamp.findings[check.binding] or {}) do findings[#findings + 1] = finding end
        end
    end
    return findings
end

-- item returns findings per requirement set of the item's family; view-wide
-- check findings belong to every set.
function M.item(compiled: types.Compiled, item: types.Product, lineage: types.Lineage, view_wide: { types.Finding }): (domain_types.Readiness?, error?)
    local out: domain_types.Readiness = {}
    local family = compiled.families[item.family]
    for _, req in ipairs(family and family.requirements or {}) do
        local findings, err = M.requirement(compiled, item, lineage, req)
        if not findings then return nil, err end
        for _, f in ipairs(view_wide) do findings[#findings + 1] = f end
        out[req.id] = findings
    end
    return out
end

-- channel returns the findings that keep an item from a channel, and nil for an
-- item outside the families the channel carries.
function M.channel(compiled: types.Compiled, item: types.Product, lineage: types.Lineage, channel: types.Channel,
    view_wide: { types.Finding }): ({ types.Finding }?, error?)
    if channel.families then
        local carried = false
        for _, f in ipairs(channel.families) do if f == item.family then carried = true end end
        if not carried then return nil end
    end
    local findings: { types.Finding } = {}
    local family = compiled.families[item.family]
    local by_id: { [string]: types.Requirement } = {}
    for _, req in ipairs(family and family.requirements or {}) do by_id[req.id] = req end
    for _, id in ipairs(channel.requirements) do
        local req = by_id[id]
        if not req then
            findings[#findings + 1] = { code = "no_requirement_set", set = id }
        else
            local required, err = M.requirement(compiled, item, lineage, req)
            if not required then return nil, err end
            for _, f in ipairs(required) do
                f.set = id
                findings[#findings + 1] = f
            end
        end
    end
    for _, f in ipairs(view_wide) do findings[#findings + 1] = f end
    return findings
end

return M
