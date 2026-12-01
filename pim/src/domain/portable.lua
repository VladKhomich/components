-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local failure = require("failure")
local references = require("references")
local resolve = require("resolve")
local types = require("types")

local M = {}
M.BYTES = 4194304
M.LINE_BYTES = 1048576
M.LINES = 1000
M.STRUCTURE_ENTRIES = 65536

-- Bound JSON structure before decoding.
function M.structure(text:string): (error?,integer?)
    local depth,entries=0,0
    local quoted,escaped=false,false
    for i=1,#text do
        local c=text:sub(i,i)
        if quoted then
            if escaped then escaped=false elseif c=='\\' then escaped=true elseif c=='"' then quoted=false end
        elseif c=='"' then quoted=true;entries=entries+1
        elseif c=='{' or c=='[' then depth=depth+1;entries=entries+1
        elseif c=='}' or c==']' then depth=depth-1
        elseif c==',' or c==':' then entries=entries+1 end
        if depth>24 or entries>M.STRUCTURE_ENTRIES then return failure.invalid("portable JSON exceeds structural limits", { code = "import_chunk_limit" }),nil end
    end
    return nil,entries
end

function M.values_of(compiled: types.Compiled, document: types.Document): ({ types.ExportedValue }, { types.ExportedValue })
    local by_id = compiled.by_id or {}
    local plain: { types.ExportedValue } = {}
    local refs: { types.ExportedValue } = {}
    for key, coords in pairs(document) do
        local attr = by_id[math.tointeger(tonumber(key)) or 0]
        if attr then
            for ctx_key, cell in pairs(coords) do
                local entry: types.ExportedValue = { attr = attr.code, ctx = resolve.parse_ctx(ctx_key), source = cell.s }
                if cell.c then entry.cleared = true else entry.value = cell.p end
                local product_ref = false
                if cell.p ~= nil then
                    for _, occurrence in ipairs(references.collect(attr, cell.p)) do
                        if occurrence.value.ref[1] == "product" then product_ref = true end
                    end
                end
                if product_ref then refs[#refs + 1] = entry else plain[#plain + 1] = entry end
            end
        end
    end
    return plain, refs
end

return M
