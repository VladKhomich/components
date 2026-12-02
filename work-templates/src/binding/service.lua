-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local catalog = require("catalog")
local reads = require("reads")
local schemas = require("schemas")
local types = require("types")
local work = require("work")
local M = {}

function M.list(input: unknown): (types.List?, error?)
    local err = schemas.check(schemas.list, input)
    if err then return nil, err end
    return reads.list(input :: types.BoardRequest)
end

function M.publish(input: unknown): (types.Record?, error?)
    local err = schemas.check(schemas.publish, input)
    if err then return nil, err end
    return catalog.publish(input :: types.Publish)
end

function M.archive(input: unknown): (types.Archive?, error?)
    local err = schemas.check(schemas.config, input)
    if err then return nil, err end
    return catalog.archive(input :: types.Pinned)
end

function M.instantiate(input: unknown): (work.ApplyResult?, error?)
    local err = schemas.check(schemas.instantiate, input)
    if err then return nil, err end
    return catalog.instantiate(input :: types.Instantiate, "request")
end

return M
