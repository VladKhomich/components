-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Relation quantifiers: { rel, dir?, q = some|every|none, where? } asks about the
-- items a typed link reaches. The range is the live items of the same board; a
-- link counts while its target is live. A link across boards reaches an item this
-- query cannot read, so every and none, which must account for all of the range,
-- answer false over one.
local types = require("types")

local M = {}

-- MAX_HOPS bounds how many relations one branch of a tree may cross.
M.MAX_HOPS = 3

local KEYS: { [string]: boolean } = { rel = true, dir = true, q = true, where = true, children = true }
local QUANTIFIERS: { [string]: boolean } = { some = true, every = true, none = true }

local function invalid(message: string): error
    return errors.new({ details = { code = "invalid_filter" }, kind = errors.INVALID, message = message })
end

function M.parse(relations: { [string]: types.Relation }, raw: { [string]: unknown }, hop: integer): (types.RelationPredicate?, error?)
    for k in pairs(raw) do
        if not KEYS[k] then return nil, invalid("relation condition has unknown key " .. tostring(k)) end
    end
    local q = raw.q
    if type(q) ~= "string" or not QUANTIFIERS[q] then return nil, invalid("graph condition takes q as some, every or none") end
    if q == "every" and raw.where == nil then return nil, invalid("every needs a where") end
    if hop >= M.MAX_HOPS then return nil, invalid("a filter tree crosses too many graph edges") end
    if raw.children ~= nil then
        if raw.children ~= true or raw.rel ~= nil or raw.dir ~= nil then return nil, invalid("children takes true and has no direction or relation") end
        return { kind = "relation", q = q, children = true }, nil
    end
    if type(raw.rel) ~= "string" then return nil, invalid("relation condition needs rel") end
    local relation = relations[raw.rel :: string]
    if not relation then return nil, invalid("unknown relation " .. tostring(raw.rel)) end
    local dir = raw.dir or "outward"
    if dir ~= "outward" and dir ~= "inward" then return nil, invalid("relation condition takes dir as outward or inward") end
    if relation.symmetric and raw.dir ~= nil then return nil, invalid("symmetric relation " .. relation.id .. " has no direction") end
    return { kind = "relation", q = q, relation = relation, dir = dir }, nil
end

return M
