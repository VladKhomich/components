-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local function create(db)
    assert(db:execute([[CREATE TABLE example_third_attachment (
        attachment_id text PRIMARY KEY, catalog_id text NOT NULL UNIQUE)]]))
    assert(db:execute([[CREATE TABLE example_third_sample (
        catalog_id text NOT NULL, product_id text NOT NULL, sku text NOT NULL,
        attachment_id text NOT NULL REFERENCES example_third_attachment(attachment_id) ON DELETE CASCADE,
        projected integer NOT NULL DEFAULT 0, PRIMARY KEY (catalog_id, product_id))]]))
    assert(db:execute("CREATE INDEX example_third_sample_attachment ON example_third_sample(attachment_id)"))
    assert(db:execute("CREATE INDEX example_third_sample_scope ON example_third_sample(catalog_id, projected, product_id)"))
    assert(db:execute("CREATE INDEX example_third_sample_sku ON example_third_sample(catalog_id, projected, sku, product_id)"))
end

local function drop(db)
    assert(db:execute("DROP TABLE example_third_sample"))
    assert(db:execute("DROP TABLE example_third_attachment"))
end

return require("migration").define(function()
    migration("01 inspection", function()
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
