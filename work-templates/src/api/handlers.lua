-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")
local http = require("http")
local http_errors = require("http_errors")
local json = require("json")
local security = require("security")
local types = require("types")

local function endpoint(invoke: (types.TemplatesClient, unknown) -> (unknown, error?)): () -> ()
    return function()
        local response, request = http.response(), http.request()
        if not response or not request then return end
        response:set_content_type(http.CONTENT.JSON)
        if not security.actor() then
            response:set_status(http.STATUS.UNAUTHORIZED)
            response:write_json(http_errors.response(errors.new({ kind = errors.PERMISSION_DENIED,
                message = "authentication required", details = { code = "access_denied" } })))
            return
        end
        local raw, err = request:body()
        local result
        if not err then
            local body = (not raw or raw == "") and {} or json.decode(raw)
            if type(body) == "table" then
                local input = body :: types.Map
                input.board_id = tostring(request:param("id") or "")
                local handle
                handle, err = client.templates()
                if handle then result, err = invoke(handle, input) end
            else
                err = errors.new({ kind = errors.INVALID, message = "invalid json", details = { code = "invalid_json" } })
            end
        end
        if err then
            response:set_status(http_errors.classify(err))
            response:write_json(http_errors.response(err))
        else
            response:set_status(http.STATUS.OK)
            response:write_json({ success = true, data = result })
        end
    end
end

return {
    list = endpoint(function(handle, input) return handle:list(input) end),
    publish = endpoint(function(handle, input) return handle:publish(input) end),
    archive = endpoint(function(handle, input) return handle:archive(input) end),
    instantiate = endpoint(function(handle, input) return handle:instantiate(input) end),
}
