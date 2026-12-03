-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local migration_api = require("migration")

local UP = {
    [[CREATE TABLE kickside_work_templates_attachment (
        board_id text PRIMARY KEY, attachment_id text NOT NULL UNIQUE)]],
    [[CREATE TABLE kickside_work_templates_version (
        attachment_id text NOT NULL, template_id text NOT NULL, version text NOT NULL,
        record text NOT NULL, published bigint NOT NULL, archived bigint NOT NULL DEFAULT 0,
        PRIMARY KEY (attachment_id, template_id, version))]],
    [[CREATE INDEX kickside_work_templates_expiry ON kickside_work_templates_version
        (attachment_id, archived, template_id, version) WHERE archived > 0]],
    [[CREATE TABLE kickside_work_templates_request (
        board_id text NOT NULL, actor_id text NOT NULL, key text NOT NULL,
        request text NOT NULL, claimed_at bigint, seq bigint,
        PRIMARY KEY (board_id, actor_id, key))]],
    [[CREATE INDEX kickside_work_templates_request_expiry ON kickside_work_templates_request
        (board_id, seq, actor_id, key) WHERE seq IS NOT NULL]],
    [[CREATE INDEX kickside_work_templates_claim_expiry ON kickside_work_templates_request
        (claimed_at, board_id, actor_id, key) WHERE seq IS NULL AND claimed_at IS NOT NULL]],
    [[CREATE TABLE kickside_work_templates_retirement (
        id integer PRIMARY KEY CHECK (id = 1), cursor text NOT NULL)]],
}

local DOWN = {
    "DROP TABLE kickside_work_templates_retirement",
    "DROP TABLE kickside_work_templates_request",
    "DROP TABLE kickside_work_templates_version",
    "DROP TABLE kickside_work_templates_attachment",
}

local function execute(db, statements: { string }, sqlite: boolean)
    for _, statement in ipairs(statements) do
        if sqlite and statement:find("^CREATE TABLE ") then statement = statement:gsub("bigint", "integer") .. " STRICT" end
        local _, err = db:execute(statement)
        if err then error(errors.wrap(err, "Work Templates migration")) end
    end
end

return migration_api.define(function()
    migration("01 create Work Templates tables", function()
        database("sqlite", function()
            up(function(db) execute(db, UP, true) end)
            down(function(db) execute(db, DOWN, true) end)
        end)
        database("postgres", function()
            up(function(db) execute(db, UP, false) end)
            down(function(db) execute(db, DOWN, false) end)
        end)
    end)
end)
