-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local function create(db)
    assert(db:execute([[CREATE TABLE example_shelf_attachments (
        attachment_id text PRIMARY KEY, catalog_id text NOT NULL)]]))
    assert(db:execute([[CREATE TABLE example_shelf_stock (
        catalog_id text NOT NULL, product_id text NOT NULL, bin text NOT NULL,
        attachment_id text NOT NULL REFERENCES example_shelf_attachments(attachment_id),
        PRIMARY KEY (catalog_id, product_id))]]))
    assert(db:execute("CREATE INDEX example_shelf_stock_bin ON example_shelf_stock(catalog_id, bin, product_id)"))
    assert(db:execute("CREATE INDEX example_shelf_stock_attachment ON example_shelf_stock(attachment_id)"))
end

local function drop(db)
    assert(db:execute("DROP TABLE example_shelf_stock"))
    assert(db:execute("DROP TABLE example_shelf_attachments"))
end

return require("migration").define(function()
    migration("01 shelf", function()
        database("sqlite", function()
            up(create)
            down(drop)
        end)
        database("postgres", function()
            up(create)
            down(drop)
        end)
    end)
end)
