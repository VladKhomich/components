-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local access = require("access")
local catalog_repo = require("catalog_repo")
local codec = require("codec")
local database = require("database")
local failure = require("failure")
local narrow = require("narrow")
local persist_types = require("persist_types")
local portable = require("portable")
local product_repo = require("product_repo")
local term_repo = require("term_repo")
local types = require("types")

local M = {}

type View = {
    declaration: types.Declaration,
    configs: types.JsonObject,
    vocabularies: { string },
    term_page: (string, string?, string) -> (types.ExportedTerm?, error?),
    product_page: (integer, string) -> ({ types.ExportedProduct }?, error?),
}
M.View = View

-- Every page uses the transaction that captured the schema.
function M.schema_view<T>(catalog_id: string, consume: (View) -> (T?, error?)): (T?, error?)
    local caller, access_err = access.reader(catalog_id)
    if access_err or not caller then return nil, access_err end
    local result, _, err = database.with_snapshot(catalog_id, function(tx: persist_types.Executor, catalog: types.CatalogState): (T?, error?)
        local declaration, declaration_err = catalog_repo.declaration(tx, catalog_id, catalog.generation)
        if declaration_err then return nil, errors.wrap(declaration_err, "declaration") end
        if not declaration then return nil, failure.corrupt("catalog generation is missing") end

        local configs: types.JsonObject = {}
        for id, state in pairs(catalog.plugin_state) do
            if state.active then configs[id] = state.config end
        end
        local vocabularies: { string } = {}
        for code in pairs(catalog.compiled.vocabularies) do vocabularies[#vocabularies + 1] = code end
        table.sort(vocabularies)

        local function term_page(vocabulary: string, parent: string?, after: string): (types.ExportedTerm?, error?)
            local raw, read_err = term_repo.sibling(tx, catalog_id, vocabulary, parent, after)
            if read_err or not raw then return nil, read_err end
            local row, decode_err = codec.decode_row(raw, { code = "text", labels = "json", retired = "int" })
            if decode_err or not row then return nil, decode_err end
            return { vocabulary = vocabulary, code = row.code :: string, parent = narrow.text(raw.parent),
                labels = row.labels :: { [string]: string }, retired = row.retired == 1 }, nil
        end

        local function product_page(after_level: integer, after_id: string): ({ types.ExportedProduct }?, error?)
            local rows, read_err = product_repo.export_page(tx, catalog_id, after_level, after_id, 10)
            if read_err or not rows then return nil, read_err end
            local page: { types.ExportedProduct } = {}
            for i, raw in ipairs(rows) do
                local row, decode_err = codec.decode_row(raw, {
                    product_id = "text", sku = "text", family = "text", level = "int", status = "text", document = "json",
                })
                if decode_err or not row then return nil, decode_err end
                local plain, refs = portable.values_of(catalog.compiled, row.document :: types.Document)
                page[i] = { product_id = row.product_id :: string, sku = row.sku :: string, family = row.family :: string,
                    level = row.level :: integer, parent_sku = narrow.text(row.parent_sku), status = row.status :: string,
                    values = plain, refs = refs }
            end
            return page, nil
        end

        return consume({ declaration = declaration, configs = configs, vocabularies = vocabularies,
            term_page = term_page, product_page = product_page })
    end)
    return result, err
end

return M
