-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local http = require("http")
local security = require("security")
local contract = require("contract")
local http_errors = require("http_errors")
local work = require("work")
local M = {}

function M.fail(res: http.Response, err: error)
    local status = http_errors.classify(err)
    if (err:details() or {}).code == "authentication_required" then status = http.STATUS.UNAUTHORIZED end
    res:set_status(status)
    res:write_json(http_errors.response(err))
end

function M.begin(): (http.Request?, http.Response?, string?, error?)
    local req, res = http.request(), http.response()
    if not req or not res then
        local err = errors.new({ kind = errors.UNAVAILABLE, message = "HTTP context required",
            details = { code = "http_context_required" } })
        if not res then return nil, nil, nil, err end
        M.fail(res, err)
        return nil, nil, nil, nil
    end
    res:set_content_type(http.CONTENT.JSON)
    if not security.actor() then
        M.fail(res, errors.new({ kind = errors.PERMISSION_DENIED, message = "authentication required",
            details = { code = "authentication_required" } }))
        return nil, nil, nil, nil
    end
    local id = tostring(req:param("id") or "")
    if not id:find("%S") then
        M.fail(res, errors.new({ kind = errors.INVALID, message = "board id required",
            details = { code = "board_id_required" } }))
        return nil, nil, nil, nil
    end
    return req, res, id, nil
end

function M.board(): (work.BoardClient?, error?)
    local definition, err = contract.get("kickside.work:board")
    if err then return nil, err end
    local board, open_err = definition:with_actor(security.actor()):with_scope(security.scope()):open()
    return board :: work.BoardClient?, open_err
end

return M
