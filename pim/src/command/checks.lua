-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local consts = require("consts")
local evaluate = require("evaluate")
local failure = require("failure")
local runner = require("runner")
local types = require("types")
local threads = require("threads")
local writer = require("writer")

local M = {}

function M.interactive(catalog: types.CatalogState, item: types.Product, lineage: types.Lineage, deadline_ns: integer): (types.CheckStamp?, error?)
    local findings, err = evaluate.interactive(catalog.compiled, item, lineage, runner.run, deadline_ns)
    if err or not findings then return nil, err end
    return { generation = catalog.generation, findings = findings }, nil
end

function M.stamp(catalog_id: string, result: types.CheckedBody, head: integer, deadline: types.Deadline): (integer?, error?)
    local seq, err = writer.system(catalog_id, { { type = consts.EVENTS.PRODUCT_CHECKED, body = result } },
        { subject = "p:" .. result.product_id, version = result.version, head = head }, deadline)
    if err and (threads.mismatch(err, "version_mismatch") or threads.mismatch(err, "head_mismatch")) then
        return nil, failure.catalog_changed(err)
    end
    return seq, err
end

return M
