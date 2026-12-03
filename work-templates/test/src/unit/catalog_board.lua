-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local work = require("work")
local client = require("client")

local M = { missing_client = false }

function M.board(): (work.BoardClient?, error?)
    if M.missing_client then return nil, nil end
    local schema: unknown = { generation = 1 }
    local client: unknown = { get_schema = function() return schema :: work.SchemaView, nil end }
    return client :: work.BoardClient, nil
end

function M.fail_apply(run, after_commit: boolean?)
    local open = client.board
    client.board = function()
        local board, err = open()
        if not board then return nil, err end
        local fault: unknown = { apply = function(_, request: work.ApplyRequest)
            if request.replay_only then return board:apply(request) end
            if after_commit then assert(board:apply(request)) end
            return nil, errors.new({ kind = errors.UNAVAILABLE, message = "Injected Work apply failure", retryable = true,
                details = { code = "work_apply_unavailable" } })
        end }
        return fault :: work.BoardClient, nil
    end
    local ok, result, err = pcall(run)
    client.board = open
    assert(ok, result)
    return result, err
end

return M
