-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")
local store = require("store")

type Body = { token: string? }
type Input = {
    thread_id: string,
    projection: { body: Body },
    range: { from_seq: integer, to_seq: integer },
}

local function run(input: Input): ({ body: Body, last_seq: integer }?, error?)
    local catalog, open_err = client.open()
    if open_err or not catalog then return nil, open_err end
    local body = input.projection.body
    local page, feed_err = catalog:plugin_feed({
        catalog_id = input.thread_id, plugin = "example.shelf.binding:plugin",
        kind = "example.shelf.binding:stock", token = body.token,
    })
    if feed_err or not page then return nil, feed_err end

    local _, err = store.with_db(function(db: store.DB)
        local tx, begin_err = db:begin()
        if begin_err or not tx then return nil, begin_err end
        local _, write_err = store.apply_page(tx, input.thread_id, page, body.token == nil or page.gap ~= nil)
        if write_err then
            tx:rollback()
            return nil, write_err
        end
        return tx:commit()
    end)
    if err then return nil, err end

    body.token = page.token
    return { body = body, last_seq = page.done and input.range.to_seq or input.range.from_seq - 1 }, nil
end

return { run = run }
