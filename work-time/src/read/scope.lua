-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")
local work = require("work")
local db = require("db")
local totals = require("totals")

local function changed(): error
    return errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "Time scope changed during the read",
        details = { code = "scope_page_changed" } })
end

local function match(request: work.ScopeRequest, minutes: integer?, over: integer?): (work.ScopeResult?, error?)
    local handle, open_err = client.board()
    if not handle then return nil, open_err end
    local selected, err = handle:plugin_context({ board_id = request.board_id, plugin = "kickside.work.time:plugin" })
    if err or not selected then return nil, err end
    if selected.as_of ~= request.stamp.as_of or selected.generation ~= request.stamp.generation then return nil, changed() end
    local attachment = selected.attachment_id
    if not attachment then return { ids = table.create(1, 0) }, nil end
    return db.with_db(function(ex: db.DB): (work.ScopeResult?, error?)
        return db.with_snapshot(ex, function(tx: db.Transaction): (work.ScopeResult?, error?)
            local revision, revision_err = totals.scope_revision(tx, attachment)
            if revision_err then return nil, revision_err end
            if not revision then return nil, changed() end
            local prefix = attachment .. "/" .. tostring(revision) .. "/"
            local after = request.after
            if after and after:sub(1, #prefix) ~= prefix then return nil, changed() end
            local rows, err = totals.scope_page(tx, attachment, after and after:sub(#prefix + 1) or "", request.limit + 1)
            if err or not rows then return nil, err end
            local ids: { string } = table.create(1, 0)
            for i = 1, math.min(request.limit, #rows) do
                local row = rows[i]
                if (not minutes or row.minutes > minutes) and (not over or row.over_estimate == over) then ids[#ids + 1] = row.item_id end
            end
            return { ids = ids, after = rows[request.limit + 1] and prefix .. rows[request.limit].item_id or nil }, nil
        end)
    end)
end

return { match = match }
