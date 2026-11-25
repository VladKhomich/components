-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")
local command = require("command")
local reader = require("reader")

return {
    open = fixture.open,
    get_projection_cursor = reader.get_projection_cursor,
    register_projection = command.register_projection,
    remove_projection = command.remove_projection,
}
