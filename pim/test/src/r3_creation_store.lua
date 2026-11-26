-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local database = require("database")
local M={}
local fail=true
function M.reset(value) fail=value~=false end
-- This fixture injects the registration result after the real reservation
-- retry. The Jobs integration exercises Component's native producer admission.
function M.register_root_attachment(request,catalog_id,manifest)
    assert(request.private_context.catalog_id==catalog_id)
    assert(request.private_context.pim_plugin=="app:bare_plugin")
    assert(manifest=="app:bare_plugin_manifest")
    assert(type(request.private_context.pim_creation)=="string")
    return {success=true,component_id=request.component_id}
end
function M.with_db(fn) return database.with_db(fn) end
function M.with_tx(what,fn)
    return database.with_tx(what,function(tx,dialect)
        local wrapped={query=function(_self,s,p) return tx:query(s,p) end,
            execute=function(_self,s,p)
                if fail and s:find("INSERT INTO kickside_pim_creation",1,true) then
                    fail=false
                    return nil,errors.new({kind=errors.UNAVAILABLE,retryable=true,message="transient provenance failure"})
                end
                return tx:execute(s,p)
            end}
        return fn(wrapped,dialect)
    end)
end
return M
