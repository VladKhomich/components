-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local security = require("security")
local work = require("work")

local function attached(input: work.PluginActivation): (boolean?, error?)
    local definition, err = contract.get("kickside.core:threads")
    if not definition then return nil, err end
    local threads, open_err = definition:with_actor(security.actor()):with_scope(security.scope()):open()
    if not threads then return nil, open_err end
    local code = input.config.code :: string
    local _, emit_err = threads:emit({
        component_id = input.attachment_id, impl_id = "example.dispatch:attachment",
        type = "example.dispatch.events:code.recorded", body = { code = code },
        external = { external_id = code, external_source = "example.dispatch" },
    })
    if emit_err then return nil, emit_err :: error end
    return true, nil
end

local function released(): boolean return true end

return { attached = attached, released = released }
