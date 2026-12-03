-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local preview = require("preview")
local security = require("security")
local http = require("http")
local http_errors = require("http_errors")

local function check()
    assert(not security.actor(), "An actor is present")
    local token, err = preview.token({
        board_id = "board", sprint_id = "sprint", head = 1, generation = 1, sprint_version = 1, members = {},
    }, "snapshot-token")
    assert(not token)
    local failure = assert(err)
    local response = assert(http.response())
    response:set_status(http_errors.classify(failure))
    return response:write_json(http_errors.response(failure))
end

return { check = check }
