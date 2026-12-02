-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local migration_api = require("migration")

local function create(db)
    assert(db:execute([[CREATE TABLE example_shelf_attachment (
        attachment_id TEXT PRIMARY KEY, board_id TEXT NOT NULL, active BOOLEAN NOT NULL
    )]]))
    assert(db:execute([[CREATE INDEX example_shelf_board ON example_shelf_attachment (board_id, active, attachment_id)]]))
    assert(db:execute([[CREATE TABLE example_shelf_item (
        attachment_id TEXT NOT NULL REFERENCES example_shelf_attachment (attachment_id),
        item_id TEXT NOT NULL, PRIMARY KEY (attachment_id, item_id)
    )]]))
end

local function drop(db)
    assert(db:execute("DROP TABLE example_shelf_item"))
    assert(db:execute("DROP TABLE example_shelf_attachment"))
end

return migration_api.define(function()
    migration("01 create Shelf membership index", function()
        database("sqlite", function() up(create); down(drop) end)
        database("postgres", function() up(create); down(drop) end)
    end)
end)
