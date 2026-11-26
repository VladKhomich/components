-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local clock = require("clock")
local codec = require("codec")
local consts = require("consts")
local persist_types = require("persist_types")
local threads = require("threads")
local types = require("types")
local writer = require("writer")

local M = {}

function M.purge(catalog_id: string, rows: { persist_types.Row }, deadline: clock.Deadline): (integer?, error?)
    local purged = 0
    local at = clock.now()
    local actor = writer.actor_id()
    for _, row in ipairs(rows) do
        local product_id, id_err = codec.need(row, "product_id")
        if id_err or not product_id then return nil, id_err end
        local version, version_err = codec.need_int(row, "version")
        if version_err or not version then return nil, version_err end
        local subject = "p:" .. product_id
        local body: types.ProductBody = { product_id = product_id, actor = actor, at = at }
        local seq, err = writer.system(catalog_id, { { type = consts.EVENTS.PRODUCT_PURGED, subject = subject, body = body } },
            { subject = subject, version = version }, deadline)
        if err and not threads.mismatch(err, "version_mismatch") then return nil, err end
        if seq then purged = purged + 1 end
    end
    return purged, nil
end

function M.reap_assets(catalog_id: string, ids: { string }, head: integer, deadline: clock.Deadline): (boolean?, error?)
    local seq, err = writer.system(catalog_id, {
        { type = consts.EVENTS.ASSETS_REAPING, subject = "assets", body = { ids = ids } },
    }, { head = head }, deadline)
    if err and threads.mismatch(err, "head_mismatch") then return false, nil end
    if err then return nil, err end
    return seq ~= nil, nil
end

return M
