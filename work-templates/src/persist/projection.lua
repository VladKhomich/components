-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local db = require("db")
local repo = require("repo")
local types = require("types")
local PUBLISHED = "kickside.work.templates:template.published"
local ARCHIVED = "kickside.work.templates:template.archived"

local function run(input: types.Projection): ({ body: types.Map, last_seq: integer }?, error?)
    return db.with_db(function(handle)
        return db.with_tx(handle, function(tx)
            for _, event in ipairs(input.events) do
                if event.type == PUBLISHED or event.type == ARCHIVED then
                    local _, err = repo.fold(tx, input.thread_id, event.body.template_id, event.body.version,
                        event.seq, event.type == PUBLISHED)
                    if err then return nil, err end
                end
            end
            return { body = input.projection.body, last_seq = input.range.to_seq }, nil
        end)
    end)
end

return { run = run }
