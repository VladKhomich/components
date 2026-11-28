-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local component = require("component")
local consts = require("consts")
local ctx = require("ctx")
local error_envelope = require("error_envelope")
local export = require("export")
local failure = require("failure")
local fs = require("fs")
local import = require("import")
local json = require("json")
local portable = require("portable")
local portable_io = require("portable_io")
local term_line = require("term_line")
local types = require("types")
local read_types = require("read_types")

local M = {}

local function fail(err: error): types.PortableResult
    err = failure.coded(err, "internal")
    return { success = false, error = err:message(), kind = err:kind(), message = err:message(),
        retryable = err:retryable(), details = err:details() :: types.JsonObject? }
end

local function destination(args: types.PortableArgs): (string?, fs.FS?, error?)
    local catalog_id = ctx.get("component_id")
    if type(catalog_id) ~= "string" or catalog_id == "" then return nil, nil, failure.invalid("no component_id in context") end
    local _, err = component.validate_access(catalog_id, component.ACCESS.ADMIN)
    if err then return nil, nil, errors.wrap(err, "catalog access denied") end
    local storage, storage_err = fs.get(args.storage_id)
    if storage_err then return nil, nil, errors.wrap(storage_err, "storage") end
    return catalog_id, storage, nil
end

function M.export(args: types.PortableArgs): types.PortableResult
    local catalog_id, storage, err = destination(args)
    if err or not catalog_id or not storage then return fail(err :: error) end
    local path = args.path .. "/"
    local result, snapshot_err = export.schema_view(catalog_id, function(view: read_types.View): (types.PortableResult?, error?)
        local files = { "data/schema.json", "data/terms.jsonl", "data/plugin-configs.json" }
        local ok, parent_err = portable_io.ensure_parent(storage, path .. files[1])
        if parent_err or not ok then return nil, parent_err end
        for _, document in ipairs({ { name = files[1], value = view.declaration }, { name = files[3], value = view.configs } }) do
            local encoded, encode_err = json.encode(document.value)
            if encode_err then return nil, errors.wrap(encode_err, "encode " .. document.name) end
            local _, write_err = storage:writefile(path .. document.name, encoded)
            if write_err then return nil, errors.wrap(write_err, "write " .. document.name) end
        end

        local term_file, open_err = storage:open(path .. files[2], "w")
        if open_err or not term_file then return nil, open_err end
        local term_count = 0
        local function write_terms(): error?
            for _, vocabulary in ipairs(view.vocabularies) do
                local stack: { { parent: string?, after: string } } = { { after = "" } }
                while #stack > 0 do
                    local frame = stack[#stack]
                    local term, read_err = view.term_page(vocabulary, frame.parent, frame.after)
                    if read_err then return read_err end
                    if not term then
                        table.remove(stack)
                    else
                        local line, line_err = term_line.encode(term)
                        if line_err or not line then return line_err end
                        local _, write_err = term_file:write(line)
                        if write_err then return write_err end
                        term_count = term_count + 1
                        frame.after = term.code
                        if #stack > types.LIMITS.term_depth then return failure.corrupt("term hierarchy exceeds maximum depth") end
                        stack[#stack + 1] = { parent = term.code, after = "" }
                    end
                end
            end
            return nil
        end
        local term_err = error_envelope.cleanup(function() return term_file:close() end, write_terms(), "close exported terms")
        if term_err then return nil, term_err end

        local count, chunk_no = 0, 0
        local lines: { string } = {}
        local chunk_bytes, chunk_entries = 0, 0
        local function flush_products(): error?
            if #lines == 0 then return nil end
            chunk_no = chunk_no + 1
            local rel = string.format("data/products-%06d.jsonl", chunk_no)
            local _, write_err = storage:writefile(path .. rel, table.concat(lines))
            if write_err then return write_err end
            files[#files + 1] = rel
            lines, chunk_bytes, chunk_entries = {}, 0, 0
            return nil
        end
        local after_level, after_id = -1, ""
        while true do
            local page, page_err = view.product_page(after_level, after_id)
            if page_err then return nil, page_err end
            if not page or #page == 0 then break end
            for _, product in ipairs(page) do
                local line, line_err = json.encode(product)
                if line_err or not line then return nil, line_err end
                if #line > portable.LINE_BYTES then return nil, failure.invalid("export product exceeds portable line budget") end
                local structural, entries = portable.structure(line)
                if structural then return nil, structural end
                local size, entry_count = #line + 1, entries :: integer
                if chunk_bytes + size > portable.BYTES or #lines == portable.LINES
                    or chunk_entries + entry_count > portable.STRUCTURE_ENTRIES then
                    local flush_err = flush_products()
                    if flush_err then return nil, flush_err end
                end
                lines[#lines + 1] = line .. "\n"
                chunk_bytes, chunk_entries = chunk_bytes + size, chunk_entries + entry_count
                count = count + 1
                after_level, after_id = product.level, product.product_id
            end
        end
        local flush_err = flush_products()
        if flush_err then return nil, flush_err end
        return { success = true, manifest = { impl_id = consts.CATALOG_IMPL, slots = {}, files = files,
            counts = { terms = term_count, products = count, product_files = chunk_no } } }, nil
    end)
    if snapshot_err then return fail(snapshot_err) end
    return result :: types.PortableResult
end

function M.import_into(args: types.PortableArgs): types.PortableResult
    local catalog_id, storage, err = destination(args)
    if err or not catalog_id or not storage then return fail(err :: error) end
    local id_map, import_err = import.start(catalog_id, storage, args)
    if import_err or not id_map then return fail(import_err :: error) end
    return { success = true, id_map = id_map, warnings = {} }
end

return M
