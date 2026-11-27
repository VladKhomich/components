-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local ctx = require("ctx")
local contract = require("contract")
local store = require("store")

type Attachment = { catalog_id: string, attachment_id: string }

local function attached(input: Attachment)
    local attached, err = store.with_db(function(db)
        return store.attach(db, input.catalog_id, input.attachment_id)
    end)
    if err then return nil, err end
    local definition, lookup_err = contract.get("kickside.core:threads")
    if lookup_err then return nil, lookup_err end
    local threads, open_err = definition:open()
    if open_err then return nil, open_err end
    local _, thread_err = threads:ensure_thread({ component_id = input.attachment_id,
        impl_id = "example.third.binding:attachment", thread_class = "example_inspection" })
    if thread_err then return nil, thread_err end
    return attached, nil
end

local function detached(input: Attachment)
    return store.with_db(function(db)
        return store.detach(db, input.attachment_id)
    end)
end

local function delete()
    local id = ctx.get("component_id") :: string
    local removed, err = store.with_db(function(db) return store.delete(db, id) end)
    if err then return nil, err end
    return { success = true, deleted = removed }, nil
end

return { attached = attached, detached = detached, delete = delete }
