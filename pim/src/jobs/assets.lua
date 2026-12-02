-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local asset_repo = require("asset_repo")
local funcs = require("funcs")
local consts = require("consts")
local failure = require("failure")
local database = require("database")
local maintenance = require("maintenance")
local policy = require("policy")
local time = require("time")
local persist_types = require("persist_types")
local jobs_types = require("jobs_types")

local M = {}

function M.collect(db: persist_types.Database, catalog: string, limit: integer, now: string, teardown: boolean?): (jobs_types.Collected?, error?)
    local rows, err = asset_repo.collectable(db, catalog, limit + 1, teardown)
    if err or not rows then return nil, err end
    local out: jobs_types.Collected = {deleted = 0, spent = 0, more = #rows > limit}
    for i = 1, math.min(#rows, limit) do
        local row = rows[i]
        local due = row.due_at :: string?
        if teardown and tonumber(row.adopting) == 1 and due and not policy.asset_reap_due(due, now) then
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
                end, db)
                if forget_err then return nil, forget_err end
                out.deleted = out.deleted + 1
            end
        end
    end
    return out, nil
end

function M.retain(db: persist_types.Database, catalog: string, limit: integer, now: string): (jobs_types.Collected?, error?)
    if limit < 1 then return {deleted = 0, spent = 0, more = false}, nil end
    local collected, collect_err = M.collect(db, catalog, limit, now)
    if collect_err or not collected then return nil, collect_err end
    if collected.spent >= limit then
        collected.more = true
        return collected, nil
    end
    local capacity = limit - collected.spent
    local candidates, scan_err = asset_repo.due(db, catalog, capacity, now)
    if scan_err or not candidates then return nil, scan_err end
    if #candidates.ids > 0 then
        local _, reap_err = maintenance.reap_assets(catalog, candidates.ids, candidates.head :: integer)
        if reap_err then return nil, reap_err end
        collected.spent = collected.spent + #candidates.ids
        -- Collection needs the reap fence to fold before it can remove bytes.
        local at, parse_err = time.parse(time.RFC3339, now)
        if parse_err or not at then return nil, parse_err end
        collected.deadline_ms = at:add(2 * time.SECOND):unix_nano() // time.MILLISECOND
    end
    local deadline, deadline_err = asset_repo.deadline(db, catalog, now)
    if deadline_err then return nil, deadline_err end
    if deadline then
        collected.deadline_ms = collected.deadline_ms and math.min(collected.deadline_ms, deadline) or deadline
    end
    return collected, nil
end

return M
