-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_repo = require("board_repo")
local funcs = require("funcs")
local logger = require("logger")
local database = require("database")
local failure = require("failure")
local writer = require("writer")
local locate = require("locate")
local trim = require("text").trim
local read_threads = require("read_threads")
local threads = require("threads")
local receipts = require("receipts")
local clock = require("clock")
local consts = require("consts")
local domain = require("domain")
local limits = require("limits")
local ui_app = require("ui_app")
local M = {}

function M.update(request: domain.UpdateRequest): (domain.UpdateResult?, error?)
    local access_err = writer.require_access(request.board_id, writer.admin_access())
    if access_err then return nil, access_err end
    if request.key_prefix ~= nil then return nil, failure.invalid("board key prefix is immutable", { code = "prefix_immutable" }) end
    if request.ui_app and request.ui_app ~= "" then
        local binding_err = ui_app.validate(request.ui_app)
        if binding_err then return nil, binding_err end
    end
    local title = request.title and trim(request.title) or nil
    if title == "" then return nil, failure.invalid("board title must be nonblank", { code = "board_title_blank" }) end
    if title and #title > 255 then return nil, failure.invalid("board title exceeds 255 bytes", { code = "board_title_too_long" }) end
    local deadline, deadline_err = limits.deadline("command_deadline_ms")
    if deadline_err or not deadline then return nil, deadline_err end
    local head, herr = receipts.covered(request.board_id, deadline)
    if herr or not head then return nil, herr end
    local db, derr = database.open()
    if derr or not db then return nil, derr end
    local previous, perr = board_repo.get_meta(db, request.board_id)
    db:release()
    if perr then return nil, perr end
    if not previous then previous, perr = locate.metadata(request.board_id, writer.admin_access()) end
    if perr or not previous then return nil, perr end
    local metadata: domain.BoardMeta = { title = title or previous.title,
        description = request.description or previous.description,
        icon = request.icon or previous.icon, ui_app = request.ui_app or previous.ui_app }
    if metadata.title == previous.title and metadata.description == previous.description and metadata.icon == previous.icon
        and metadata.ui_app == previous.ui_app then
        return { board_id = request.board_id, status = "unchanged", as_of = head }, nil
    end
    local event: domain.Event = { type = consts.EVENTS.BOARD_UPDATED, subject = "board", body = {
        title = metadata.title, description = metadata.description, icon = metadata.icon, ui_app = metadata.ui_app } }
    receipts.decorate(event, writer.actor_id(), writer.stamp_now(), "api", nil, nil)
    local client, cerr = read_threads.open()
    if cerr or not client then return nil, cerr end
    local seq, aerr = threads.append(client, request.board_id, { { group = "board", events = { event }, ops = {}, expect_head = head, caller_expect = true } })
    if aerr then return nil, aerr end
    local as_of, werr = receipts.covered(request.board_id, deadline, seq)
    if werr then return nil, werr end
    local _, publish_err = funcs.call("kickside.work.command:publish_meta", { thread_id = request.board_id })
    if publish_err then logger:warn("Work board metadata publication failed", { board_id = request.board_id, error = tostring(publish_err) }) end
    return { board_id = request.board_id, status = "updated", seq = seq, as_of = as_of }, nil
end

return M
