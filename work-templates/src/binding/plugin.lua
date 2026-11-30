-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0

local ctx = require("ctx")
local db = require("db")
local repo = require("repo")

local function describe(): { [string]: unknown }
    return {
        interface_version = 1,
        title = "Work Templates",
        description = "Saves reusable item presets so people can create common items in one step.",
        icon = "tabler:template",
        category = "Templates",
        attachment = "kickside.work.templates:attachment",
        manifest = "kickside.work.templates:attachment_manifest",
        attachment_actor = "system:kickside.work.templates.writer",
        capabilities = {
            projections = { {
                kind = "kickside.work.templates:request_receipts",
                input = "events",
                events = { "kickside.work.events:command.recorded" },
                worker = "kickside.work.templates.persist:request_projection",
            } },
            tools = {
                { id = "kickside.work.templates.traits:tool_list", access = "read" },
                { id = "kickside.work.templates.traits:tool_publish", access = "write" },
                { id = "kickside.work.templates.traits:tool_archive", access = "write" },
                { id = "kickside.work.templates.traits:tool_instantiate", access = "write" },
            },
        },
    }
end

local function validate_config(): boolean
    return true
end

local function attached(input: { board_id: string, attachment_id: string }): (boolean?, error?)
    return db.with_db(function(handle) return repo.attach(handle, input.board_id, input.attachment_id) end)
end

local function detached(input: { attachment_id: string }): (boolean?, error?)
    return db.with_db(function(handle) return repo.detach(handle, input.attachment_id) end)
end

local function delete(): ({ success: boolean }?, error?)
    local id = ctx.get("component_id")
    if type(id) ~= "string" or id == "" then
        return nil, errors.new({ kind = errors.INVALID, message = "catalog attachment id is required",
            details = { code = "component_id_required" } })
    end
    return db.with_db(function(handle)
        return db.with_tx(handle, function(tx)
            local _, err = repo.detach(tx, id)
            if err then return nil, err end
            local _, delete_err = repo.delete(tx, id)
            if delete_err then return nil, delete_err end
            return { success = true }, nil
        end)
    end)
end

return { describe = describe, validate_config = validate_config, attached = attached, detached = detached, delete = delete }
