-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")
local json = require("json")
local work = require("work")

local function query(board: string, code: unknown, stamp: work.ReadStamp, limit: integer, cursor: work.Cursor?,
    moved: string): ({ string }?, work.Cursor?, error?)
    local work_board, open_err = client.board()
    if not work_board then return nil, nil, open_err end
    local where: work.Where = { field = "dispatch_code", op = "eq", value = code }
    local page, err = work_board:query({ board_id = board, where = where, min_seq = stamp.as_of, limit = limit, after = cursor })
    if not page then return nil, nil, err end
    if page.as_of ~= stamp.as_of or page.generation ~= stamp.generation then
        return nil, nil, errors.new({ kind = errors.CONFLICT, message = "The board changed during Dispatch lookup.",
            details = { code = moved } })
    end
    local ids: { string } = {}
    for _, item in ipairs(page.items) do ids[#ids + 1] = item.id end
    return ids, page.after, nil
end

local function match(input: work.ScopeRequest): (work.ScopeResult?, error?)
    local code = (input.params.code or {}).eq
    if code == nil then return { ids = {} }, nil end
    local cursor: work.Cursor?
    if input.after then
        local decoded, err = json.decode(input.after)
        if err then return nil, err end
        cursor = decoded :: work.Cursor
    end
    local ids, after, err = query(input.board_id, code, input.stamp, input.limit, cursor, "scope_page_changed")
    if not ids then return nil, err end
    if not after then return { ids = ids }, nil end
    local token, encode_err = json.encode(after)
    if encode_err then return nil, encode_err end
    return { ids = ids, after = token }, nil
end

local function resolve_ids(input: work.SearchRequest): (work.SearchMatch?, error?)
    local ids, after, err = query(input.board_id, input.query, input.stamp, math.min(input.limit, 200), nil,
        "search_snapshot_changed")
    if not ids then return nil, err end
    return { ids = ids, incomplete = after ~= nil }, nil
end

return { match = match, resolve_ids = resolve_ids }
