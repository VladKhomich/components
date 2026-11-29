-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")
-- HTTP adapters over the kickside.work:board contract. Each endpoint opens the
-- contract under the request's actor and answers { success, data } or the
-- platform's error classification; the contract owns access and validation.
local http = require("http")
local json = require("json")
local board_client = require("board_client")
local security = require("security")
local work = require("work")
local http_errors = require("http_errors")

local M = {}

-- types.Envelope is the JSON body every endpoint answers.

function M.respond(res: http.Response, status: number, body: types.Envelope)
    res:set_status(status)
    res:write_json(body)
end

local function failure(err: error): (number, types.Envelope)
    local status = http_errors.classify(err)
    return status, http_errors.response(err) :: types.Envelope
end

function M.reject(res: http.Response, err: error)
    local status, body = failure(err)
    M.respond(res, status, body)
end

function M.invalid_json(res: http.Response)
    M.reject(res, errors.new({ kind = errors.INVALID, retryable = false, message = "invalid json",
        details = { code = "invalid_json" } }))
end


local function begin(): (http.Response?, http.Request?)
    local res, req = http.response(), http.request()
    if not res or not req then return nil, nil end
    res:set_content_type(http.CONTENT.JSON)
    if not security.actor() then
        local _, body = failure(errors.new({ details = { code = "access_denied" },  kind = errors.PERMISSION_DENIED, retryable = false, message = "authentication required" }))
        M.respond(res, http.STATUS.UNAUTHORIZED, body)
        return nil, nil
    end
    return res, req
end

local function body_of(req: http.Request): types.Body?
    local text = tostring(req:body() or "")
    if text == "" then return {} end
    local decoded: unknown = json.decode(text)
    if type(decoded) ~= "table" then return nil end
    return decoded :: types.Body
end

function M.call(method: string, input: types.Body, name: work.ContractName?,
    dispatch: ((string, unknown) -> (unknown, error?))?): (number, types.Envelope)
    local data, err
    if dispatch then data, err = dispatch(method, input)
    else data, err = board_client.call(method, input, name) end
    if err then
        local status, envelope = failure(err)
        return status, envelope
    end
    return http.STATUS.OK, { success = true, data = data }
end

function M.endpoint(method: string, param: string?, name: work.ContractName?,
    dispatch: ((string, unknown) -> (unknown, error?))?)
    local res, req = begin()
    if not res or not req then return end
    local input = body_of(req)
    if not input then return M.invalid_json(res) end
    if param then input[param] = tostring(req:param("id") or "") end
    if not dispatch and method == "list" and (name == nil or name == "packs") then
        for _, name in ipairs({ "limit", "after" }) do
            local raw = req:query(name)
            if raw ~= nil then input[name] = tonumber(raw) or raw end
        end
    end
    if method == "list" and name == "packs" then input.pack = req:query("pack") end
    if not dispatch and method == "list" and name == nil then
        input.ui_app = req:query("ui_app")
        local counts = req:query("include_counts")
        if counts == "true" then input.include_counts = true
        elseif counts == "false" then input.include_counts = false
        elseif counts ~= nil then input.include_counts = counts end
    end
    if method == "get_schema" and name == nil and input.include_extensions ~= nil then
        name = "consumer_board"
    end
    local status, body = M.call(method, input, name, dispatch)
    if method == "list_packs" and status == http.STATUS.OK then
        local endpoint, endpoint_err = security.can("access", "kickside.work.api:create.endpoint")
        if endpoint_err then return M.reject(res, endpoint_err) end
        local can_create = false
        if endpoint then
            local allowed, err = security.can("work.board.create", "kickside.work.binding:board")
            if err then return M.reject(res, err) end
            can_create = allowed == true
        end
        (body.data :: types.Body).can_create_board = can_create
    end
    M.respond(res, status, body)
end

return M
