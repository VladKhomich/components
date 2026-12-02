-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local failure = require("failure")
local rules = require("rules")
local search_text = require("search_text")
local types = require("types")
local M = {}

function M.validate_text(text: unknown): error?
    if type(text) ~= "string" or #text == 0 or #text > 4096 then
        return failure.invalid("match holds 1..4096 bytes", { code = "invalid_match" })
    end
    if not search_text.fold(text) then
        return failure.invalid("match is UTF-8 text without NUL bytes", { code = "invalid_match" })
    end
    return nil
end

-- A shared lexical index may use only fields readable by every board reader.
function M.validate_reads(compiled: types.Compiled, reads: { string }, adopting: boolean?): error?
    if #reads == 0 then return nil end
    local fields: { [string]: types.Field } = {}
    local by_id: { [integer]: types.Field } = {}
    for _, field in ipairs(compiled.fields) do
        fields[field.code], by_id[field.id] = field, field
    end
    local subject = { compiled = compiled, model = { fields = fields, by_id = by_id } } :: types.Board
    for _, code in ipairs(reads) do
        local field = fields[code]
        if not field then return failure.invalid("search reads unknown field " .. code, { code = "search_field_unknown" }) end
        if not rules.field(subject, field, "read", nil) then
            if not adopting then return rules.denied(code) end
            return failure.invalid("search input must be readable by every board reader: " .. code,
                { code = "search_field_restricted" })
        end
    end
    return nil
end

function M.predicate(reader: types.Reader, text: string): (types.Predicate?, error?)
    local results = reader.search_ids
    if not results then return { kind = "match", ids = {} }, nil end
    local parts: { types.PredicateChild } = {}
    for _, id in ipairs(reader.search or {}) do
        local by_match = results.scopes[id]
        if by_match then
            local found = by_match[text]
            if not found then return nil, failure.invalid("Search inputs changed during compilation", { code = "search_unavailable" }) end
            parts[#parts + 1] = { kind = "match", ids = found.ids, incomplete = found.incomplete }
        end
    end
    return { kind = "or", children = parts }, nil
end

return M
