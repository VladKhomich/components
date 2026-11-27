-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local ctx = require("ctx")
local store = require("store")

type Attachment = { catalog_id: string, attachment_id: string }

local function attached(input: Attachment)
    return store.with_db(function(db)
        return store.attach(db, input.catalog_id, input.attachment_id)
    end)
end

local function detached(input: Attachment)
    return store.with_db(function(db)
        return store.clear(db, input.attachment_id)
    end)
end

local function delete()
    local id = ctx.get("component_id") :: string
    local removed, err = store.with_db(function(db)
        return store.remove(db, id)
    end)
    if err then return nil, err end
    return { success = true, deleted = removed }
end

return { attached = attached, detached = detached, delete = delete }
