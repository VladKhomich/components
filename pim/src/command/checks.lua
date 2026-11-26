-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local consts = require("consts")
local evaluate = require("evaluate")
local runner = require("runner")
local types = require("types")
local threads = require("threads")
local clock = require("clock")

local M = {}

function M.interactive(catalog: types.Catalog, item: types.Product, lineage: types.Lineage): types.CheckStamp
    return { generation = catalog.generation, findings = evaluate.interactive(catalog.compiled, item, lineage, runner.run) }
end

type Append = (string, { types.Event }, types.ThreadExpect, clock.Deadline) -> (integer?, error?)

function M.stamp(append: Append, catalog_id: string, result: types.CheckedBody, head: integer, deadline: clock.Deadline): (integer?, error?)
    local seq, err = append(catalog_id, { { type = consts.EVENTS.PRODUCT_CHECKED, body = result } },
        { subject = "p:" .. result.product_id, version = result.version, head = head }, deadline)
    if err and (threads.mismatch(err, "version_mismatch") or threads.mismatch(err, "head_mismatch")) then return nil, nil end
    return seq, err
end

return M
