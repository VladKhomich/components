-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local db = require("db")
local repo = require("repo")
local work = require("work")

local function match(input: work.ScopeRequest): (work.ScopeResult?, error?)
    return db.with_db(function(ex)
        return repo.match(ex, input.board_id, input.after or "", input.limit)
    end)
end

return { match = match }
