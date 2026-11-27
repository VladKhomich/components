-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local bulk = require("bulk")
local storage = require("storage")
local domain = require("domain")

local M = {}
local HISTORY_COLUMNS: { storage.Column } = { { name = "board_id" }, { name = "seq" }, { name = "n" }, { name = "subject" }, { name = "kind" },
    { name = "field_id" }, { name = "before" }, { name = "after" }, { name = "actor" }, { name = "source" }, { name = "origin" }, { name = "at" } }

function M.page(tx: storage.Executor, board_id: string, subject: string?, before_seq: integer?, before_n: integer?, limit: integer): ({ domain.Row }?, error?)
    local params: storage.SqlParams = { board_id }
    local where = "board_id = $1"
    if subject then
        params[#params + 1] = subject
        where = where .. " AND subject = $" .. #params
    end
    if before_seq and before_n then
        params[#params + 1] = before_seq
        local a = #params
        params[#params + 1] = before_n
        where = where .. " AND (seq < $" .. a .. " OR (seq = $" .. a .. " AND n < $" .. #params .. "))"
    end
    params[#params + 1] = limit
    return tx:query("SELECT * FROM kickside_work_change WHERE " .. where .. " ORDER BY seq DESC, n DESC LIMIT $" .. #params, params)
end

function M.insert(tx: storage.Executor, rows: { storage.SqlParams }, per: integer): (boolean?, error?)
    return bulk.insert(tx, "kickside_work_change", HISTORY_COLUMNS, rows, per)
end

return M
