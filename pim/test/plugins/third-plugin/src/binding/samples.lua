-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")
local store = require("store")
local types = require("types")

local PLUGIN = "example.third.binding:plugin"
type FeedInput = {
    thread_id: string,
    projection: { body: { token: string? } },
    range: { from_seq: integer, to_seq: integer },
}

local function match(input: types.ScopeMatchRequest)
    local sku = input.params.sku and input.params.sku.eq
    return store.with_db(function(db)
        return store.match(db, input.catalog_id, sku :: string?, input.after, input.limit)
    end)
end

local function project(input: types.ProjectionInput)
    local ids: { string } = {}
    for i, event in ipairs(input.events or {}) do
        ids[i] = (event.body :: { product_id: string }).product_id
    end
    local _, write_err = store.with_db(function(db: store.DB)
        local tx, begin_err = db:begin()
        if begin_err or not tx then return nil, begin_err end
        local _, project_err = store.project(tx, input.thread_id, ids)
        if project_err then
            tx:rollback()
            return nil, project_err
        end
        return tx:commit()
    end)
    if write_err then return nil, write_err end
    return { body = {}, last_seq = input.range.to_seq }, nil
end

local function feed(input: FeedInput)
    local catalog, open_err = client.open()
    if open_err or not catalog then return nil, open_err end
    local page, err = catalog:plugin_feed({ catalog_id = input.thread_id, plugin = PLUGIN,
        kind = "example.third.binding:feed", token = input.projection.body.token })
    if err or not page then return nil, err end
    return {
        body = { token = page.token },
        last_seq = page.done and input.range.to_seq or input.range.from_seq - 1,
    }, nil
end

return { match = match, project = project, feed = feed }
