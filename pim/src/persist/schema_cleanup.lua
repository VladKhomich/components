-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Schema fan-out resumes from the rows left by each committed bounded page.
local cleanup_rows = require("cleanup_rows")
local asset_repo = require("asset_repo")
local release_repo = require("release_repo")
local references = require("references")
local types = require("types")
local persist_types = require("persist_types")
local M = {}
type Result = { rows: integer, more: boolean }

function M.run(tx: persist_types.Executor, catalog: types.Catalog, event: types.SchemaEvent, budget: integer): (Result?, error?)
    local before, after = catalog.compiled, event.body.compiled
    local catalog_id = catalog.catalog_id
    local spent = 0
    local function remove(name: string, keys: string, where: string, params: persist_types.SqlParams): (boolean?, error?)
        local n, more, err = cleanup_rows.page(tx, name, keys, where, params, budget - spent)
        if err or not n then return nil, err end
        spent = spent + n
        return more, nil
    end
    local kept: { [integer]: boolean } = {}
    for _, attr in pairs(after.attributes) do kept[attr.id] = true end
    local removed: { integer } = {}
    for _, attr in pairs(before.attributes) do if not kept[attr.id] then removed[#removed + 1] = attr.id end end
    table.sort(removed)
    for _, id in ipairs(removed) do
        local prior = (before.by_id or {})[id]
        if prior and references.has_asset(prior.config) then
            local dropped, err = asset_repo.drop_attribute(tx, catalog_id, id, budget - spent)
            if err or not dropped then return nil, err end
            spent = spent + dropped.rows
            if dropped.more then return { rows = spent, more = true }, nil end
        end
        for _, t in ipairs({ { "kickside_pim_ref", "product_id, attribute_id, ctx, path" },
            { "kickside_pim_unique_value", "attribute_id, value_key" }, { "kickside_pim_attribute_usage", "attribute_id" } }) do
            local more, err = remove(t[1], t[2], "catalog_id = $1 AND attribute_id = $2", { catalog_id, id })
            if err then return nil, err end
            if more then return { rows = spent, more = true }, nil end
        end
    end
    local channels: { string } = {}
    for id in pairs(before.channels or {}) do if not (after.channels or {})[id] then channels[#channels + 1] = id end end
    table.sort(channels)
    for _, channel in ipairs(channels) do
        local withdrawn, err = release_repo.withdraw_channel(tx, catalog_id, channel, event.seq, event.body.at, budget - spent)
        if err or not withdrawn then return nil, err end
        spent = spent + withdrawn.rows
        if withdrawn.more then return { rows = spent, more = true }, nil end
    end
    local vocabularies: { string } = {}
    for code in pairs(before.vocabularies) do if not after.vocabularies[code] then vocabularies[#vocabularies + 1] = code end end
    table.sort(vocabularies)
    for _, code in ipairs(vocabularies) do
        for _, t in ipairs({ { "kickside_pim_term", "vocabulary, code" }, { "kickside_pim_merge", "vocabulary, from_code" } }) do
            local more, err = remove(t[1], t[2], "catalog_id = $1 AND vocabulary = $2", { catalog_id, code })
            if err then return nil, err end
            if more then return { rows = spent, more = true }, nil end
        end
    end
    return { rows = spent, more = false }, nil
end
return M
