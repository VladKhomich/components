-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local statements = {
    [[CREATE TABLE work_move_schema_race (board_id TEXT PRIMARY KEY)]],
    [[CREATE TABLE work_binding_fault (board_id TEXT PRIMARY KEY, fault TEXT NOT NULL,
        installs INTEGER NOT NULL DEFAULT 0, appends INTEGER NOT NULL DEFAULT 0, installation TEXT)]],
    [[CREATE TABLE work_keyed_churn (board_id TEXT PRIMARY KEY, item_id TEXT NOT NULL)]],
    [[CREATE TABLE work_schema_guard_probe (board_id TEXT PRIMARY KEY, action TEXT NOT NULL, calls TEXT NOT NULL)]],
    [[CREATE TABLE work_delivery_probe (board_id TEXT PRIMARY KEY, mode TEXT NOT NULL,
        calls INTEGER NOT NULL DEFAULT 0, request TEXT)]],
    [[CREATE TABLE app_work_retention_restore (board_id TEXT PRIMARY KEY, item_id TEXT NOT NULL,
        arrived INTEGER NOT NULL, released INTEGER NOT NULL)]],
    [[CREATE TABLE app_work_retirement_retry (board_id TEXT PRIMARY KEY, phase INTEGER NOT NULL, names TEXT NOT NULL)]],
    [[CREATE TABLE work_test_reindex_gate (board_id TEXT PRIMARY KEY, refuse INTEGER NOT NULL)]],
    [[CREATE TABLE work_receipt_probe (board_id TEXT PRIMARY KEY, seq BIGINT NOT NULL)]],
    [[CREATE TABLE work_receipt_probe_hidden AS SELECT * FROM kickside_work_receipt WHERE 1 = 0]],
    [[CREATE TABLE work_apply_ack_hold (board_id TEXT PRIMARY KEY)]],
    [[CREATE TABLE app_work_operation_race (board_id TEXT PRIMARY KEY, actor_id TEXT NOT NULL)]],
    [[CREATE TABLE app_work_authorization_fault (board_id TEXT NOT NULL, mask INTEGER NOT NULL,
        kind TEXT NOT NULL, PRIMARY KEY (board_id, mask))]],
    [[CREATE TABLE work_deferred_gate (board_id TEXT PRIMARY KEY, principal_id TEXT NOT NULL,
        released INTEGER NOT NULL, arrived INTEGER NOT NULL, stop_after INTEGER NOT NULL DEFAULT 0)]],
    [[CREATE INDEX work_deferred_gate_principal ON work_deferred_gate (principal_id)]],
    [[CREATE TABLE work_bulk_page_gate (board_id TEXT PRIMARY KEY, arrived INTEGER NOT NULL, released INTEGER NOT NULL,
        interrupt INTEGER NOT NULL, seq BIGINT)]],
    [[CREATE TABLE work_bulk_progress_gate (board_id TEXT PRIMARY KEY, arrived INTEGER NOT NULL, released INTEGER NOT NULL)]],
    [[CREATE TABLE work_test_pack_pause (board_id TEXT PRIMARY KEY, value TEXT NOT NULL)]],
}

local function create(db)
    for _, statement in ipairs(statements) do
        local _, err = db:execute(statement)
        if err then error(err) end
    end
end

return require("migration").define(function()
    migration("Work Threads fixtures", function()
        database("sqlite", function() up(create) end)
        database("postgres", function() up(create) end)
    end)
end)
