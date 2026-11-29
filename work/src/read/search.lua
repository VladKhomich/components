-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local domain = require("domain")
local plugins = require("plugins")
local types = require("types")

local function prepare(reader: types.Reader, board: types.Board, matches: { [string]: boolean }): (types.SearchResults?, error?)
    for text in pairs(matches) do
        local err = domain.validate_text(text)
        if err then return nil, err end
    end
    local choices, err = plugins.admit(reader)
    if err or not choices then return nil, err end
    local prepared: types.SearchResults = { scopes = {} }
    local stamp = { generation = board.generation, as_of = board.applied_seq }
    local restricted = board.compiled.visibility ~= nil
    for _, choice in ipairs(choices) do
        local client, err = plugins.open(choice.id)
        if err or not client then return nil, err end
        local by_match: { [string]: types.SearchMatch } = {}
        for text in pairs(matches) do
            local match, err = plugins.resolve_ids(client, choice.id,
                { board_id = board.board_id, query = text, limit = 1000, stamp = stamp, restricted = restricted })
            if err or not match then return nil, err end
            by_match[text] = match
            if match.incomplete then prepared.incomplete = true end
        end
        prepared.scopes[choice.id] = by_match
    end
    return prepared, nil
end

return { prepare = prepare }
