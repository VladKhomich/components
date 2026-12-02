-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local requests = require("requests")
local commands = require("commands")

return { delete = function(input: unknown): (unknown, error?)
    local err = requests.parse("delete", input)
    if err then return nil, err end
    local request = input :: { board_id: string }
    return commands.delete(request.board_id)
end }
