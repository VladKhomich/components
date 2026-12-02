-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local request = require("request")
local component = require("component")
local M = {}

function M.get()
    local _, res, id, begin_err = request.begin()
    if begin_err then return nil, begin_err end
    if not res or not id then return end
    local mask, access_err = component.validate_access(id, component.ACCESS.READ)
    if access_err then
        if errors.is(access_err, errors.PERMISSION_DENIED) then
            access_err = errors.new({ kind = errors.PERMISSION_DENIED, message = "board read access required",
                details = { code = "board_access_denied" } })
        end
        return request.fail(res, access_err)
    end
    local board, err = request.board()
    if err or not board then return request.fail(res, err :: error) end
    local access = { read = true, write = (mask & component.ACCESS.WRITE) ~= 0, admin = (mask & component.ACCESS.ADMIN) ~= 0 }
    local options
    if access.admin then
        local options_err
        options, options_err = board:schema_options({ board_id = id })
        if options_err then return request.fail(res, options_err) end
    else
        -- The component ACL also covers other kinds. Work confirms the ID names a board.
        local _, read_err = board:get_schema({ board_id = id })
        if read_err and (read_err:details() or {}).code ~= "board_schema_missing" then return request.fail(res, read_err) end
        options = { plugins = table.create(1, 0), field_types = table.create(1, 0), guards = table.create(1, 0),
            scopes = table.create(1, 0), ui_apps = table.create(1, 0) }
    end
    res:write_json({ success = true, data = { access = access, schema_options = options } })
end

return M
