-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local access = require("access")
local failure = require("failure")
local item_view = require("item_view")
local operation_batch = require("operation_batch")
local plugin_access = require("plugin_access")
local preparers = require("preparers")
local schema_repo = require("schema_repo")
local shape = require("shape")
local storage = require("storage")
local types = require("types")
local work = require("work")

local M = {}

type Selection = work.ReadStamp & { binding: string, compiled: work.Compiled }

function M.prepare(ctx: types.PlanContext, op: work.Op, generation: integer?): ({ work.Op }?, types.TransitionAuthority?, error?)
    local item_id = op.item :: string
    local selected, err = access.with_snapshot(ctx.board_id, ctx.head, function(tx: storage.Executor, board: work.Board): (Selection?, error?)
        if board.applied_seq ~= ctx.head then return nil, failure.head_changed() end
        if generation and generation ~= board.generation then return nil, failure.generation_changed(board.generation) end
        local item, err = item_view.find(tx, board, { id = item_id })
        if err then return nil, err end
        if not item or item.life ~= "live" then
            return nil, errors.new({ kind = errors.NOT_FOUND, message = "item not found", details = { code = "item_not_found" } })
        end
        local process, perr = schema_repo.process(tx, board, item)
        if not process then return nil, perr end
        for _, edge in ipairs(process.transitions) do
            if edge.id == op.transition and edge.preparer then return { binding = edge.preparer, compiled = board.compiled }, nil end
        end
        return nil, failure.invalid("input requires a prepared transition", { code = "transition_preparer_missing" })
    end)
    if not selected then return nil, nil, err end

    -- Release the snapshot before the preparer can call Work back.
    local plugin, owner_err = preparers.owner(selected.compiled, selected.binding)
    if not plugin then return nil, nil, owner_err end
    local context, context_err = plugin_access.context({ board_id = ctx.board_id, plugin = plugin })
    if not context then return nil, nil, context_err end
    if context.as_of ~= ctx.head or context.generation ~= selected.generation then return nil, nil, failure.head_changed() end
    if not context.attachment_id then
        return nil, nil, errors.new({ kind = errors.UNAVAILABLE, message = "preparer attachment is pending",
            details = { code = "plugin_attachment_pending" } })
    end
    local client, open_err = preparers.open(selected.binding)
    if not client then return nil, nil, open_err end
    local answer, prepare_err = client:prepare({
        board_id = ctx.board_id, attachment_id = context.attachment_id, config = context.config or table.create(0, 1),
        item = item_id, transition = op.transition :: string, input = op.input :: work.JsonObject,
        as_of = ctx.head, generation = selected.generation :: integer,
    })
    if prepare_err then return nil, nil, prepare_err end
    local invalid = shape.check(operation_batch.preparer_result, answer, "transition preparer result")
    if invalid then return nil, nil, invalid end
    local ops = (answer :: work.PrepareResult).ops
    for _, extra in ipairs(ops) do
        if extra.input ~= nil then return nil, nil, failure.invalid("preparers cannot return nested input") end
    end
    ops[#ops + 1] = op
    return ops, { owner = selected.binding, operation = op }, nil
end

return M
