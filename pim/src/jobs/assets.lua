-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local asset_repo = require("asset_repo")
local clock = require("clock")
local funcs = require("funcs")
local consts = require("consts")
local failure = require("failure")
local database = require("database")
local maintenance = require("maintenance")
local policy = require("policy")
local time = require("time")
local persist_types = require("persist_types")

local M = {}
type Collected = { deleted: integer, spent: integer, more: boolean, deadline_ms: integer?, error: error? }

function M.collect(catalog: string, limit: integer, teardown: boolean?): (Collected?, error?)
    local rows, err = database.with_db(function(db: persist_types.Executor) return asset_repo.collectable(db, catalog, limit + 1, teardown) end)
    if err or not rows then return nil, err end
    local out: Collected = {deleted = 0, spent = 0, more = #rows > limit}
    for i = 1, math.min(#rows, limit) do
        local row = rows[i]
        local due = row.due_at :: string?
        if teardown and tonumber(row.adopting) == 1 and due and not policy.asset_reap_due(due, clock.now()) then
            local at, parse_err = time.parse(time.RFC3339, due)
            if parse_err or not at then return nil, parse_err end
            local until_ms = at:unix_nano() // 1000000
            out.deadline_ms = out.deadline_ms and math.min(out.deadline_ms, until_ms) or until_ms
        else
            local id = row.asset_id :: string
            local reply, reap_err = funcs.call("kickside.uploads:reap_component_upload",
                { component_id = catalog, version_id = id, owner_impl = consts.CATALOG_IMPL })
            if not reap_err and (type(reply) ~= "table" or type(reply.deleted) ~= "boolean") then
                reap_err = failure.corrupt("asset collection returned no result")
            end
            out.spent = out.spent + 1
            if reap_err then
                out.error = out.error or reap_err
            else
                local _, forget_err = database.with_tx("retire collected asset", function(tx: persist_types.Executor)
                    return asset_repo.forget(tx, catalog, id)
                end)
                if forget_err then return nil, forget_err end
                out.deleted = out.deleted + 1
            end
        end
    end
    return out, nil
end

function M.retain(catalog: string, limit: integer): (Collected?, error?)
    if limit < 1 then return {deleted = 0, spent = 0, more = false}, nil end
    local collected, collect_err = M.collect(catalog, limit)
    if collect_err or not collected then return nil, collect_err end
    if collected.spent >= limit then
        collected.more = true
        return collected, nil
    end
    local capacity = limit - collected.spent
    local candidates, scan_err = database.with_db(function(db: persist_types.Executor)
        return asset_repo.due(db, catalog, capacity)
    end)
    if scan_err or not candidates then return nil, scan_err end
    if #candidates.ids > 0 then
        local _, reap_err = maintenance.reap_assets(catalog, candidates.ids, candidates.head :: integer)
        if reap_err then return nil, reap_err end
        collected.more = true
        collected.spent = collected.spent + #candidates.ids
    end
    local deadline, deadline_err = database.with_db(function(db: persist_types.Executor) return asset_repo.deadline(db, catalog) end)
    if deadline_err then return nil, deadline_err end
    collected.deadline_ms = deadline
    return collected, nil
end

return M
