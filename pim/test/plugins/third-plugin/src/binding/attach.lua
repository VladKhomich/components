-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local store = require("store")

local function attached(input: { catalog_id: string, attachment_id: string })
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

return { run = attached }
