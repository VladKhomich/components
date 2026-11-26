-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local failure = require("failure")
local plugin_schema = require("plugin_schema")
local plugin_shape = require("plugin_shape")
local types = require("types")

local M = {}

local PLUGIN = "kickside.pim:plugin"

local function unknown_plugin(id: string): error
    return failure.invalid("unknown plugin " .. id, { code = "unknown_plugin", entry = id })
end

function M.open(id: string): (types.PluginBinding?, error?)
    if id:find("?", 1, true) then return nil, unknown_plugin(id) end
    local definition, err = contract.get(PLUGIN)
    if err then return nil, failure.coded(err, "contract_unavailable") end
    local binding, oerr = definition:open(id)
    if oerr then
        if oerr:kind() == errors.PERMISSION_DENIED then
            local ids, ierr = contract.find_implementations(PLUGIN)
            if ierr or not ids then return nil, ierr end
            for _, installed in ipairs(ids) do
                if installed == id then
                    return nil, failure.invalid("plugin is not admitted", { code = "plugin_not_admitted", plugin = id })
                end
            end
            return nil, unknown_plugin(id)
        end
        if oerr:kind() == errors.NOT_FOUND then return nil, unknown_plugin(id) end
        return nil, failure.coded(oerr, "contract_unavailable")
    end
    if not binding or not contract.is(binding, PLUGIN) then return nil, unknown_plugin(id) end
    return binding :: types.PluginBinding, nil
end

local function validate_tools(plugin: types.Described): error?
    if #plugin.tools == 0 then return nil end
    local definition, err = contract.get("kickside.agents:tools")
    if err or not definition then return err end
    local service, oerr = definition:open()
    if oerr or not service then return oerr end
    for _, tool in ipairs(plugin.tools) do
        local descriptor, ferr = service:find({ id = tool.id })
        if ferr and ferr:kind() ~= errors.INVALID and ferr:kind() ~= errors.NOT_FOUND then return ferr :: error end
        if type(descriptor) ~= "table" or descriptor.id ~= tool.id or type(descriptor.input_schema) ~= "table" then
            return failure.invalid("plugin tool descriptor is incomplete",
                { code = "plugin_tool_invalid", plugin = plugin.id, tool = tool.id })
        end
    end
    return nil
end

function M.load(id: string): (types.Described?, error?)
    local binding, err = M.open(id)
    if err or not binding then return nil, err end
    local raw, derr = binding:describe(table.create(0, 1))
    if derr then return nil, failure.coded(derr, "plugin_describe_invalid") end
    local described, serr = plugin_shape.describe(id, raw)
    if serr or not described then return nil, serr end
    local source, perr = plugin_schema.parse(id, (raw :: types.JsonObject).schema)
    if perr then return nil, perr end
    described.schema = source
    local terr = validate_tools(described)
    if terr then return nil, terr end
    return described, nil
end

function M.list(): ({ types.PluginDiscovery }?, error?)
    local ids, err = contract.find_implementations(PLUGIN)
    if err or not ids then return nil, err end
    table.sort(ids)
    local out: { types.PluginDiscovery } = {}
    for _, id in ipairs(ids) do
        local described, problem = M.load(id)
        if problem and problem:kind() ~= errors.INVALID then return nil, problem end
        out[#out + 1] = { id = id, described = described, problem = problem }
    end
    return out, nil
end

-- admit checks dependencies and ownership after compilation resolves type metadata.
function M.admit(compiled: types.Compiled, previous: types.Compiled?): error?
    local active = compiled.plugins
    local was = previous and previous.plugins or {}
    compiled.seam_owners = {}
    if not next(active) and not next(was) and not next(compiled.scopes) then
        local custom = false
        for _, attr in pairs(compiled.attributes) do
            if not attr.type:find("^kickside%.pim%.types:") or attr.config.target or attr.config.members then custom = true; break end
        end
        if not custom then
            for _, family in pairs(compiled.families) do
                if #family.checks > 0 then custom = true; break end
            end
        end
        if not custom then return nil end
    end
    local owners: { [string]: string } = {}
    local conflicts: { [string]: string } = {}
    local installed, err = M.list()
    if err or not installed then return err end
    for _, entry in ipairs(installed) do
        local p = entry.described
        if p then
            for _, seam in ipairs(p.seams) do
                if owners[seam] then conflicts[seam] = conflicts[seam] or p.id
                else owners[seam] = p.id end
            end
            if active[p.id] then
                for _, required in ipairs(p.requires) do
                    if not active[required] then
                        return failure.invalid("required plugin is inactive", { code = "plugin_required", plugin = p.id, required = required })
                    end
                end
            end
        end
    end
    for seam_id, owner in pairs(owners) do
        if active[owner] and not conflicts[seam_id] then compiled.seam_owners[seam_id] = owner end
    end
    local function seam(id: string): error?
        local owner = owners[id] or (previous and previous.seam_owners and previous.seam_owners[id])
        if conflicts[id] then
            return failure.invalid("schema names a seam claimed by multiple plugins",
                { code = "plugin_seam_conflict", seam = id, plugin = owner, conflicting_plugin = conflicts[id] })
        end
        if owner and not active[owner] then
            return failure.invalid("schema names an inactive plugin's seam", { code = was[owner] and "plugin_seam_in_use" or "plugin_seam_unowned", plugin = owner, seam = id })
        end
        return nil
    end
    local function target(config: types.AttributeConfig): error?
        if config.target then
            local err = seam(config.target)
            if err then return err end
        end
        for _, member in pairs(config.members or {}) do
            local err = target(member)
            if err then return err end
        end
        return nil
    end
    for _, attribute in pairs(compiled.attributes) do
        local err = seam(attribute.type) or target(attribute.config)
        if err then return err end
    end
    for scope in pairs(compiled.scopes) do
        local err = seam(scope)
        if err then return err end
    end
    for _, family in pairs(compiled.families) do
        for _, check in ipairs(family.checks) do
            local err = seam(check.fn)
            if err then return err end
        end
    end
    return nil
end

return M
