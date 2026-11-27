-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fs = require("fs")
local json = require("json")
local error_envelope = require("error_envelope")
local failure = require("failure")
local portable = require("portable")
local types = require("types")

local M = {}

function M.text(storage:fs.FS,path:string): (string?,error?)
    local file,oerr=storage:open(path,"r")
    if oerr or not file then return nil,oerr end
    local parts:{string}={}
    local size=0
    local err:error?=nil
    while true do
        local chunk,rerr=file:read(math.min(16384,portable.BYTES+1-size))
        if rerr and not errors.is(rerr,errors.NOT_FOUND) then err=rerr;break end
        if not chunk or chunk=="" then break end
        size=size+#chunk
        if size>portable.BYTES then err=failure.invalid("portable file exceeds 4 MiB", { code = "import_chunk_limit" });break end
        parts[#parts+1]=chunk
    end
    err=error_envelope.cleanup(function() return file:close() end,err,"close portable input")
    if err then return nil,err end
    return table.concat(parts),nil
end
function M.object(storage:fs.FS,path:string): (types.JsonObject?,error?)
    local text,err=M.text(storage,path)
    if err or not text then return nil,err end
    local budget=portable.structure(text)
    if budget then return nil,budget end
    local decoded,derr=json.decode(text)
    if derr then return nil,derr end
    if type(decoded)~="table" or not text:match('^%s*{') then return nil,failure.invalid("portable JSON must be an object") end
    return decoded :: types.JsonObject,nil
end
function M.products(storage:fs.FS,path:string): ({types.ExportedProduct}?,error?)
    local text,err=M.text(storage,path)
    if err or not text then return nil,err end
    -- Inspect all line and structural budgets before decoding the first row.
    local lines:{string}={}
    local framed=text:sub(-1)=="\n" and text or text.."\n"
    for line in framed:gmatch("([^\n]*)\n") do
        if #lines>=portable.LINES then return nil,failure.invalid("portable product chunk exceeds 1000 lines", { code = "import_chunk_limit" }) end
        if #line>portable.LINE_BYTES then return nil,failure.invalid("portable product line exceeds 1 MiB", { code = "import_chunk_limit" }) end
        lines[#lines+1]=line
    end
    local budget=portable.structure(text)
    if budget then return nil,budget end
    local rows:{types.ExportedProduct}={}
    for _,line in ipairs(lines) do
        if line:match('%S') then
            local decoded,derr=json.decode(line)
            if derr then return nil,derr end
            if type(decoded)~="table" or not line:match('^%s*{') then return nil,failure.invalid("portable product must be an object") end
            rows[#rows+1]=decoded :: types.ExportedProduct
        end
    end
    return rows,nil
end
return M
