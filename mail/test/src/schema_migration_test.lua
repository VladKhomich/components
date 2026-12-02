-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry = require("registry")
local sql = require("sql")
local test = require("test")

local prefix = "kickside_mail_"
local tables = {
    "kickside_mail_message", "kickside_mail_automation_receipt", "kickside_mail_library", "kickside_mail_asset_file",
    "kickside_mail_library_asset", "kickside_mail_message_asset",
    "kickside_mail_library_reference", "kickside_mail_library_preview",
    "kickside_mail_library_history", "kickside_mail_library_upload_ref", "kickside_mail_library_live",
}

local access_paths = {
    kickside_mail_message = {"idempotency_scope,idempotency_key", "sender,created_at desc,id desc", "created_at desc,id desc",
        "sender,status,created_at desc,id desc", "status,created_at desc,id desc", "next_check_at,id",
        "finished_at,id", "template,created_at desc,id desc", "finished_at,sender"},
    kickside_mail_library = {"state,kind,name", "base,name"},
    kickside_mail_asset_file = {"due_at,upload_id"},
    kickside_mail_library_asset = {"upload_id"},
    kickside_mail_message_asset = {"upload_id"},
    kickside_mail_automation_receipt = {"message_id"},
    kickside_mail_library_reference = {"to_kind,to_name,from_kind,from_name"},
    kickside_mail_library_preview = {"expires_at,id"},
    kickside_mail_library_history = {"kind,name,seq desc", "kind,name,version"},
    kickside_mail_library_upload_ref = {"live,last_seq"},
}

local function inspect_schema(db_id: string)
    local db = assert(sql.get(db_id))
    local postgres = db:type() == sql.type.POSTGRES
    local rows, err
    if postgres then
        rows, err = db:query([[
            SELECT table_name AS name, table_name AS object_name, NULL AS definition, 'table' AS kind
                FROM information_schema.tables
                WHERE table_schema = current_schema() AND table_type = 'BASE TABLE'
            UNION ALL
            SELECT tablename, indexname, indexdef, 'index' FROM pg_indexes WHERE schemaname = current_schema()
            UNION ALL
            SELECT tablename.relname, constraints.conname, NULL, 'constraint'
                FROM pg_constraint AS constraints
                JOIN pg_class AS tablename ON tablename.oid = constraints.conrelid
                JOIN pg_namespace AS namespaces ON namespaces.oid = tablename.relnamespace
                WHERE namespaces.nspname = current_schema()
        ]])
    else
        rows, err = db:query([[
            SELECT name, name AS object_name, NULL AS definition, 'table' AS kind
                FROM main.sqlite_master WHERE type = 'table'
            UNION ALL
            SELECT tbl_name, name, sql, 'index' FROM main.sqlite_master WHERE type = 'index' AND sql IS NOT NULL
        ]])
    end
    db:release()

    local names, indexes = {}, {}
    for _, row in ipairs(assert(rows, err)) do
        if row.kind == "table" then
            names[row.name] = true
        elseif row.kind == "index" then
            local columns = row.definition:match("%(([^()]+)%)")
            if columns then indexes[row.name .. ":" .. columns:lower():gsub(",%s*", ",")] = true end
        end
    end
    return names, indexes, postgres, rows
end

return {run = test.run_cases(function()
    test.describe("Mail schema", function()
        test.it("installs one Mail schema migration for the configured database", function()
            local migrations = {}
            for _, entry in ipairs(assert(registry.find({[".meta.type"] = "migration"}))) do
                if entry.id:match("^kickside%.mail%.migrations:") then
                    migrations[#migrations + 1] = entry
                end
            end
            test.eq(#migrations, 1)
            test.eq(migrations[1].id, "kickside.mail.migrations:01_mail")
            local config = assert(registry.get("kickside.mail:db_config"))
            test.eq(config.meta.db_id, "app:db")
            test.eq(migrations[1].meta.target_db, config.meta.db_id)
        end)

        test.it("creates the prefixed Mail tables, indexes and constraints in the bound database", function()
            local config = assert(registry.get("kickside.mail:db_config"))
            local names, indexes, postgres, objects = inspect_schema(config.meta.db_id)
            for _, name in ipairs(tables) do
                test.is_true(names[name], "missing table " .. name)
                test.is_nil(names[name:gsub("^kickside_", "")], "legacy form of " .. name)
            end
            for name, paths in pairs(access_paths) do
                for _, columns in ipairs(paths) do
                    test.is_true(indexes[name .. ":" .. columns],
                        "missing access path " .. name .. "(" .. columns .. ")")
                end
            end
            test.is_nil(indexes["kickside_mail_asset_file:restore_check_at,upload_id"])
            for _, object in ipairs(objects) do
                if object.name:sub(1, #prefix) == prefix then
                    test.eq(object.object_name:sub(1, #prefix), prefix,
                        "unprefixed " .. object.kind .. " " .. object.object_name)
                end
            end
            if postgres then
                test.is_true(indexes['kickside_mail_library:kind collate "c",name collate "c"'])
                test.is_true(indexes['kickside_mail_library_asset:name collate "c"'])
            end
        end)

        test.it("installs History without a revision snapshot table", function()
            local config = assert(registry.get("kickside.mail:db_config"))
            local names = inspect_schema(config.meta.db_id)
            test.is_nil(names.kickside_mail_library_revision)
            test.is_nil(names.kickside_mail_library_revision_asset)
        end)

        test.it("advertises only current history actions", function()
            local history = assert(registry.get("kickside.mail.traits:library_history"))
            local actions = history.meta.output_schema.properties.items.items.properties.action.enum
            local expected = {"created", "edited", "base_changed", "reset", "restored", "archived", "deleted"}
            test.eq(#actions, #expected)
            for index, action in ipairs(expected) do
                test.eq(actions[index], action)
            end
        end)
    end)
end)}
