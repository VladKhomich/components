-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local base64 = require("base64")
local board = require("board")
local canonical_json = require("canonical_json")
local client = require("client")
local crypto = require("crypto")
local env = require("env")
local secret_cipher = require("secret_cipher")
local security = require("security")
local types = require("types")
local work = require("work")

local M = {}
local FIELD = board.SPRINT_FIELD
local MAX_MEMBERS = 199

function M.selection_restricted(): error
    return board.problem(errors.PERMISSION_DENIED, "selection_restricted", "Selection is unavailable under the caller's access.")
end

function M.token(snapshot: types.Snapshot, token: string?): (string?, error?)
    local actor = security.actor()
    if not actor then return nil, board.problem(errors.PERMISSION_DENIED, "authentication_required", "Authentication required.") end
    local variable, err = env.get("kickside.work.planning:encryption_key_variable")
    if err or not variable then
        return nil, board.problem(errors.UNAVAILABLE, "planning_token_unavailable", "Sprint preview protection is unavailable.")
    end
    local key, key_err = secret_cipher.load_key(variable)
    if key_err or not key then
        return nil, board.problem(errors.UNAVAILABLE, "planning_token_unavailable", "Sprint preview protection is unavailable.")
    end
    if #snapshot.members == 0 then snapshot.members = {} end
    local digest, digest_err = canonical_json.hash(snapshot)
    if not digest then return nil, digest_err end
    local context = "work-planning/close/" .. snapshot.board_id .. "/" .. actor:id()
    if not token then
        local sealed, seal_err = crypto.encrypt.aes(digest, key, context)
        if seal_err or not sealed then
            return nil, board.problem(errors.UNAVAILABLE, "planning_token_unavailable", "Sprint preview protection is unavailable.")
        end
        return base64.encode(sealed), nil
    end
    local sealed, decode_err = base64.decode(token)
    if not decode_err and sealed and crypto.decrypt.aes(sealed, key, context) == digest then return token, nil end
    return nil, board.problem(errors.INVALID, "planning_snapshot_invalid", "This snapshot token does not match the caller and preview.")
end

function M.collect(request: types.PreviewRequest, stamp: work.ReadStamp): (types.Snapshot?, error?)
    local handle, open_err = client.board()
    if not handle then return nil, open_err end
    local source, err = handle:get({ board_id = request.board_id, item = { id = request.sprint_id }, include = { "transitions" } })
    if not source then return nil, err end
    if source.as_of ~= stamp.as_of or source.generation ~= stamp.generation then return nil, board.stale() end
    if not source.access.write then
        return nil, board.problem(errors.PERMISSION_DENIED, "planning_write_required", "Sprint closure requires board WRITE.")
    end
    if source.item.type ~= "sprint" or source.item.state ~= "active" or source.item.life ~= "live" then
        return nil, board.problem(errors.INVALID, "planning_sprint_inactive", "Choose an active sprint.")
    end
    local allowed = false
    for _, edge in ipairs(source.transitions or {}) do
        if edge.id == "close" and edge.to == "closed" and not edge.region then allowed = true; break end
    end
    if not allowed then return nil, board.problem(errors.PERMISSION_DENIED, "planning_close_denied", "The sprint cannot transition to closed.") end

    local rollover = request.rollover_id
    if rollover then
        local target, target_err = board.get(request.board_id, rollover, stamp.as_of)
        if target_err and target_err:kind() ~= errors.NOT_FOUND then return nil, target_err end
        if rollover == request.sprint_id or not target or target.item.type ~= "sprint" or target.item.life ~= "live"
            or (target.item.state ~= "planned" and target.item.state ~= "active") then
            return nil, board.problem(errors.INVALID, "planning_rollover_ineligible", "Choose a different planned or active sprint on this board.")
        end
        if target.generation ~= stamp.generation then return nil, board.stale() end
    end

    local membership: work.Where = { field = FIELD, op = "eq", value = { board = request.board_id, item = request.sprint_id } }
    local selected: work.QueryResult?
    -- Prove visibility across the whole membership, including completed items.
    for _, filter in ipairs({ membership, { ["and"] = { membership,
        { field = "category", op = "in", value = { "triage", "backlog", "unstarted", "started" } } } } }) do
        local raw, err = handle:query({ board_id = request.board_id, min_seq = stamp.as_of, where = filter,
            limit = filter == membership and 1 or MAX_MEMBERS + 1, require_complete = true })
        if not raw then return nil, err end
        selected = raw
        if selected.as_of ~= stamp.as_of or selected.generation ~= stamp.generation then return nil, board.stale() end
        if selected.incomplete or selected.reindexing then
            return nil, board.problem(errors.UNAVAILABLE, "projection_pending", "Sprint membership selection is incomplete.")
        end
    end
    local page = selected :: work.QueryResult
    if page.after or #page.items > MAX_MEMBERS then
        return nil, board.problem(errors.INVALID, "planning_rollover_limit", "Use Work bulk to reduce unfinished membership to 199 issues, then preview again.")
    end
    local members: { types.Member } = {}
    for _, item in ipairs(page.items) do
        members[#members + 1] = { item_id = item.id, version = item.version }
    end
    return { board_id = request.board_id, sprint_id = request.sprint_id, rollover_id = rollover,
        head = stamp.as_of :: integer, generation = stamp.generation :: integer, sprint_version = source.item.version, members = members }, nil
end

function M.plan_close(request: types.PreviewRequest): (types.Preview?, error?)
    local context, err = board.context(request.board_id)
    if not context then return nil, err end
    local snapshot, read_err = M.collect(request, context)
    if not snapshot then return nil, read_err end
    for _, member in ipairs(snapshot.members) do
        local current, get_err = board.get(snapshot.board_id, member.item_id, snapshot.head)
        if not current then return nil, get_err end
        if current.generation ~= snapshot.generation or current.item.version ~= member.version then return nil, board.stale() end
        if not current.field_edit or current.field_edit[FIELD] ~= "editable" then return nil, M.selection_restricted() end
    end
    local token, token_err = M.token(snapshot)
    if not token then return nil, token_err end
    return { snapshot = snapshot, token = token }, nil
end

return M
