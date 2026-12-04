-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local json = require("json")
local M = {}

-- BEGIN SCHEMAS
M.config = assert(json.decode([==[{"type":"object","properties":{"board_id":{"type":"string","minLength":1,"maxLength":255,"description":"Exact Work board component id."},"template_id":{"type":"string","minLength":1,"maxLength":64,"pattern":"^[a-z][a-z0-9_-]*$","description":"Board-local template id."},"version":{"type":"string","minLength":1,"maxLength":36,"pattern":"^[0-9a-f-]{36}$","description":"An exact immutable template version from the catalog."}},"required":["board_id","template_id","version"],"additionalProperties":false}]==]))
M.input = assert(json.decode([==[{"anyOf":[{"type":"object","properties":{"overrides":{"anyOf":[{"type":"object","maxProperties":200,"additionalProperties":true,"description":"Work field codes mapped to values accepted on create."},{"type":"array","maxItems":0}]}},"required":[],"additionalProperties":false},{"type":"array","maxItems":0}]}]==]))
M.list = assert(json.decode([==[{"type":"object","properties":{"board_id":{"type":"string","minLength":1,"maxLength":255,"description":"Exact Work board component id."}},"required":["board_id"],"additionalProperties":false}]==]))
M.publish = assert(json.decode([==[{"type":"object","properties":{"board_id":{"type":"string","minLength":1,"maxLength":255,"description":"Exact Work board component id."},"template_id":{"type":"string","minLength":1,"maxLength":64,"pattern":"^[a-z][a-z0-9_-]*$","description":"Board-local template id."},"title":{"type":"string","minLength":1,"maxLength":255,"description":"Display title for this version."},"description":{"type":"string","minLength":1,"maxLength":2048,"description":"Display description for this version."},"preset":{"type":"object","properties":{"op":{"type":"string","const":"create"},"type":{"type":"string","minLength":1,"maxLength":40,"pattern":"^[a-z][a-z0-9_]*$","description":"Stable Work schema code."},"parent":{"type":"string","minLength":1,"maxLength":255,"description":"Optional visible parent item id on the same board."},"state":{"type":"string","minLength":1,"maxLength":40,"pattern":"^[a-z][a-z0-9_]*$","description":"Stable Work schema code."},"values":{"anyOf":[{"type":"object","maxProperties":200,"additionalProperties":true,"description":"Work field codes mapped to values accepted on create."},{"type":"array","maxItems":0}]}},"required":["op","type"],"additionalProperties":false},"override_fields":{"anyOf":[{"type":"array","items":{"type":"string","minLength":1,"maxLength":40,"pattern":"^[a-z][a-z0-9_]*$","description":"Stable Work schema code."},"uniqueItems":true,"maxItems":200,"description":"Field codes whose preset values an instantiation may replace or supply."},{"type":"object","maxProperties":0}]},"key":{"type":"string","minLength":1,"maxLength":255,"description":"Optional idempotency key scoped to the caller and board."}},"required":["board_id","template_id","title","preset"],"additionalProperties":false}]==]))
M.instantiate = assert(json.decode([==[{"type":"object","properties":{"board_id":{"type":"string","minLength":1,"maxLength":255,"description":"Exact Work board component id."},"template_id":{"type":"string","minLength":1,"maxLength":64,"pattern":"^[a-z][a-z0-9_-]*$","description":"Board-local template id."},"version":{"type":"string","minLength":1,"maxLength":36,"pattern":"^[0-9a-f-]{36}$","description":"An exact immutable template version from the catalog."},"key":{"type":"string","minLength":1,"maxLength":255,"description":"Caller-supplied idempotency key for this create."},"overrides":{"anyOf":[{"type":"object","maxProperties":200,"additionalProperties":true,"description":"Work field codes mapped to values accepted on create."},{"type":"array","maxItems":0}]}},"required":["board_id","template_id","version","key"],"additionalProperties":false}]==]))
-- END SCHEMAS

function M.check(schema: unknown, value: unknown): error?
    local ok, err = json.validate(schema, value)
    if not ok or err then
        return errors.new({ kind = errors.INVALID, message = "Templates request is malformed",
            details = { code = "invalid_shape" }, cause = err })
    end
    return nil
end

return M
