-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Configuration discovery retains the caller's actor and scope at every boundary.
local http = require("http")
local security = require("security")
local board_client = require("board_client")
local component = require("component")
local http_errors = require("http_errors")
local types = require("types")
local M = {}
local function fail(res: http.Response, err: error)
    res:set_status(http_errors.classify(err))
    res:write_json(http_errors.response(err))
end
local function schema_missing(err: error): boolean
    return (err:details() or {}).code == "board_schema_missing"
end
function M.get()
    local req, res = http.request(), http.response()
    if not req or not res then return nil, errors.new({ kind = errors.UNAVAILABLE, message = "HTTP context required" }) end
    res:set_content_type(http.CONTENT.JSON)
    if not security.actor() then res:set_status(401); res:write_json({ success = false, error = "authentication required" }); return end
    local id = tostring(req:param("id") or "")
    if id == "" then return fail(res, errors.new({ kind = errors.INVALID, message = "board id required" })) end
    local client, err = board_client.open()
    if err or not client then return fail(res, err :: error) end
    local board = client :: types.Board
    local granted: { [string]: boolean } = {}
    for level, mask in pairs({ read = component.ACCESS.READ, write = component.ACCESS.WRITE, admin = component.ACCESS.ADMIN }) do
        local _, access_err = component.validate_access(id, mask)
        if access_err and access_err:kind() ~= errors.PERMISSION_DENIED then return fail(res, access_err) end
        granted[level] = access_err == nil
    end
    local options: types.PluginOptions = { plugins = {}, field_types = {}, guards = table.create(1, 0),
        scopes = table.create(1, 0), ui_apps = table.create(1, 0) }
    if granted.admin then
        local found, options_err = board:schema_options({ board_id = id })
        if options_err then return fail(res, options_err) end
        if found then options = found end
    else
        local _, read_err = board:get_schema({ board_id = id })
        if read_err and not schema_missing(read_err) then return fail(res, read_err) end
    end
    local installed_types: { types.FieldTypeOption } = table.create(1, 0)
    for _, descriptor in ipairs(options.field_types) do
        if descriptor.id:find(":", 1, true) then installed_types[#installed_types + 1] = descriptor end
    end
    res:write_json({ success = true, data = { access = granted, schema_options = options, installed_types = installed_types,
        guards = options.guards, filters = options.scopes, board_apps = options.ui_apps } })
end
return M
