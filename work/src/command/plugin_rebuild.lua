-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local component = require("component")
local consts = require("consts")
local threads = require("threads")
local read_threads = require("read_threads")
local local_types = require("local_types")

local function run(request: local_types.Rebuild & { board_id: string }): (local_types.BatchResult?, error?)
    local board_id = request.board_id
    local _, aerr = component.validate_access(board_id, component.ACCESS.ADMIN)
    if aerr then return nil, aerr end
    local client, err = read_threads.open()
    if err or not client then return nil, err end
    local subject = "plugin:" .. request.plugin
    local seq, serr = threads.append(client, board_id, { { group = subject, ops = {}, caller_expect = true,
        expect_subject = "schema", expect_version = request.schema_version, events = { {
            type = consts.EVENTS.PLUGIN_REBUILD, subject = subject, trace_context = request.trace_context,
            body = { plugin = request.plugin },
        } } } })
    if serr then return nil, serr end
    return { seq = seq }, nil
end

return { run = run }
