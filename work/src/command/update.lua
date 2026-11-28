-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_repo = require("board_repo")
local funcs = require("funcs")
local logger = require("logger")
local database = require("database")
local failure = require("failure")
local writer = require("writer")
local boards = require("boards")
local trim = require("text").trim
local consts = require("consts")
local domain = require("domain")
local types = require("types")
local ui_app = require("ui_app")
local M = {}

function M.update(request: domain.UpdateRequest): (domain.UpdateResult?, error?)
    if request.key_prefix ~= nil then return nil, failure.invalid("board key prefix is immutable", { code = "prefix_immutable" }) end
    local title = request.title and trim(request.title) or nil
    if title == "" then return nil, failure.invalid("board title must be nonblank", { code = "board_title_blank" }) end
    if title and #title > 255 then return nil, failure.invalid("board title exceeds 255 bytes", { code = "board_title_too_long" }) end

    local committed, err = writer.run({ board_id = request.board_id, source = "api", access = writer.admin_access() },
        function(ctx: types.PlanContext): (types.WritePlan?, error?)
            if request.ui_app and request.ui_app ~= "" then
                local binding_err = ui_app.validate(request.ui_app)
                if binding_err then return nil, binding_err end
            end
            local previous, read_err = database.with_db(function(db)
                return board_repo.get_meta(db, ctx.board_id)
            end)
            if read_err then return nil, read_err end
            if not previous then previous, read_err = boards.metadata(ctx.board_id, writer.admin_access()) end
            if not previous then return nil, read_err end
            local metadata: domain.BoardMeta = { title = title or previous.title, description = request.description or previous.description,
                icon = request.icon or previous.icon, ui_app = request.ui_app or previous.ui_app }
            local writes: { domain.Write } = {}
            if metadata.title ~= previous.title or metadata.description ~= previous.description or metadata.icon ~= previous.icon
                or metadata.ui_app ~= previous.ui_app then
                local event: domain.Event = { type = consts.EVENTS.BOARD_UPDATED, subject = "board", body = {
                    title = metadata.title, description = metadata.description, icon = metadata.icon, ui_app = metadata.ui_app } }
                writes[1] = { group = "board", events = { event }, ops = {}, expect_head = ctx.head, caller_expect = true }
            end
            return { as_of = ctx.head, outcomes = {}, writes = writes }, nil
        end)
    if not committed then return nil, err end
    if committed.applied then
        local _, publish_err = funcs.call("kickside.work.command:publish_meta", { thread_id = request.board_id })
        if publish_err then logger:warn("Work board metadata publication failed", { board_id = request.board_id, error = tostring(publish_err) }) end
    end
    return { board_id = request.board_id, status = committed.applied and "updated" or "unchanged", seq = committed.seq, as_of = committed.as_of }, nil
end

return M
