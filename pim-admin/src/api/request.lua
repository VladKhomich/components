-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local http = require("http")
local security = require("security")
local http_errors = require("http_errors")
local error_envelope = require("error_envelope")

local M = {}

function M.fail(res: http.Response, err: error, code: string?, status: integer?)
    if code and not (err:details() or {}).code then
        err = error_envelope.wrap(err, tostring(err), { code = code })
    end
    res:set_status(status or http_errors.classify(err))
    res:write_json(http_errors.response(err))
end

function M.open(max_body: integer?): (http.Request?, http.Response?, string?, error?)
    local req, res = http.request({ max_body = max_body }), http.response()
    if not res then
        return nil, nil, nil, errors.new({ kind = errors.UNAVAILABLE, message = "HTTP context required",
            details = { code = "http_context_required" } })
    end
    res:set_content_type(http.CONTENT.JSON)
    if not req then
        M.fail(res, errors.new({ kind = errors.UNAVAILABLE, message = "HTTP context required",
            details = { code = "http_context_required" } }))
        return nil, nil, nil, nil
    end
    if not security.actor() then
        M.fail(res, errors.new({ kind = errors.PERMISSION_DENIED, message = "authentication required",
            details = { code = "authentication_required" } }), nil, 401)
        return nil, nil, nil, nil
    end
    local id = req:param("id")
    if not id or id == "" then
        M.fail(res, errors.new({ kind = errors.INVALID, message = "catalog id required",
            details = { code = "catalog_id_required" } }))
        return nil, nil, nil, nil
    end
    return req, res, id, nil
end

return M
