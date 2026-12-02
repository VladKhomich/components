-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local http = require("http")
local json = require("json")
local http_errors = require("http_errors")
local board_client = require("board_client")
local label = require("label")

local INPUT = assert(json.decode([[{"type":"object","required":["items"],"properties":{"items":{"type":"array","minItems":1,
    "maxItems":200,"uniqueItems":true,"items":{"type":"string","minLength":1,"maxLength":255}}},"additionalProperties":false}]]))
type Badge = { item: string, badge: string }

local function summary(board_id: string, items: { string }): ({ items: { Badge } }?, error?)
    local board, open_err = board_client.board()
    if not board then return nil, open_err end
    local context, context_err = board:plugin_context({ board_id = board_id, plugin = "example.shelf:plugin" })
    if not context then return nil, context_err end
    local page, query_err = board:query({ board_id = board_id, where = { field = "id", op = "in", value = items },
        min_seq = context.as_of, limit = #items, order = { field = "id" } })
    if not page then return nil, query_err end
    if page.as_of ~= context.as_of or page.generation ~= context.generation or page.incomplete or page.reindexing then
        return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true,
            message = "The board selection changed or is incomplete", details = { code = "shelf_selection_unavailable" } })
    end
    local badges: { Badge } = table.create(1, 0)
    for _, item in ipairs(page.items) do
        if item.type == "task" and label.clean(item.values.shelf_label) then
            badges[#badges + 1] = { item = item.id, badge = "shelf" }
        end
    end
    return { items = badges }, nil
end

local function run()
    local req, res = http.request(), http.response()
    if not req or not res then return end
    local body = json.decode(req:body() or "")
    local valid = body and json.validate(INPUT, body)
    local data, err
    if valid then
        local items = (body :: { items: { string } }).items :: { string }
        data, err = summary(req:param("board") :: string, items)
    else
        err = errors.new({ kind = errors.INVALID, message = "Supply 1 to 200 distinct item IDs",
            details = { code = "shelf_summary_invalid" } })
    end
    if err then
        res:set_status(http_errors.classify(err))
        return res:write_json(http_errors.response(err))
    end
    res:set_status(http.STATUS.OK)
    return res:write_json({ success = true, data = data })
end

return { run = run }
