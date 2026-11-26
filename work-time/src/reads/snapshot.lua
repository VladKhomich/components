-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local json = require("json")
local access = require("access")
local storage = require("storage")
local job_rows = require("job_rows")
local layout = require("layout")
local values = require("values")
local cursor_codec = require("cursor_codec")
local access_rows = require("access_rows")
local types = require("types")
local M = {}

type Read<T> = (storage.Transaction, types.Context) -> (T?, error?)

function M.invalid(message: string): error
    return access.problem(errors.INVALID, "invalid_time_query", message)
end

function M.limit(message: string): error
    return access.problem(errors.INVALID, "time_read_limit", message)
end

local function read<T>(tx: storage.Transaction, admitted: access.Admission, fn: Read<T>): (T?, error?)
    local board, settings, err = access.current(tx, admitted)
    if err or not board or not settings then return nil, err end
    local policy = board.compiled.visibility
    if policy then
        local rebuilding, rebuild_err = job_rows.rebuilding(tx, board, { [policy.field] = true })
        if rebuild_err then return nil, rebuild_err end
        if rebuilding then
            return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "Work visibility index is rebuilding",
                details = { code = "reindex_pending" } })
        end
    end
    local visibility, visibility_err = access_rows.condition(board, board.dialect :: string)
    if visibility_err or not visibility then return nil, visibility_err end
    return fn(tx, { admission = admitted, settings = settings, board = board,
        names = layout.names(board.board_id), visibility = visibility })
end

function M.run<T>(board_id: string, fn: Read<T>): (T?, error?)
    return storage.with_db(function(db: storage.DB): (T?, error?)
        local admitted, denied = access.admit(db, board_id, "read")
        if denied or not admitted then return nil, denied end
        return storage.with_snapshot(db, function(tx: storage.Transaction): (T?, error?)
            return read(tx, admitted, fn)
        end)
    end)
end

function M.matches(context: types.Context, query: types.Request, mode: string): string
    return values.canonical({
        mode = mode, board = context.board.board_id, attachment = context.admission.attachment_id,
        actor = context.admission.person_id, schema = context.board.digest, caller = context.board.caller,
        access = context.admission.grants, visibility = context.settings.entry_visibility,
        item = query.item, from = query.from, to = query.to, person = query.person,
        sprint = query.sprint, group_by = query.group_by,
        sort = mode == "list" and query.sort == "newest" and query.sort or nil,
        hierarchy_seq = mode == "subtree" and context.board.applied_seq or nil,
    })
end

function M.open(position: string?, context: string): (types.Row?, error?)
    if not position then return {}, nil end
    local value, err = cursor_codec.open(position, context, 4096)
    if err or not value then return nil, err end
    local decoded, decode_err = json.decode(value)
    if decode_err or type(decoded) ~= "table" then return nil, M.invalid("Malformed Time cursor") end
    return decoded :: types.Row, nil
end

function M.seal(position: types.Row, context: string): (string?, error?)
    return cursor_codec.seal(json.encode(position), context)
end

return M
