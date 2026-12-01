-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Proposals (spec 11): stored commands awaiting a decision. Proposing needs
-- catalog READ. Accepting plans the edits with the schema generation and
-- product versions the proposal was based on, with the proposal as provenance.
local failure = require("failure")
local product_repo = require("product_repo")
local types = require("types")
local persist_types = require("persist_types")
local proposals = require("proposals")
local domain_types = require("domain_types")


local M = {}
local invalid = failure.invalid

-- capture resolves product addresses and pins their versions at the guarded head.
function M.capture(db: persist_types.Executor, catalog: types.CatalogState, request: types.ProposeRequest): (domain_types.Capture?, error?)
    local compiled = catalog.compiled
    local items: { types.CapturedProposalItem } = {}
    local base: { [string]: integer } = {}
    for i, item in ipairs(request.items) do
        local ref = item.product
        local p: types.Product?
        local err: error?
        if ref.id then p, err = product_repo.get(db, catalog.catalog_id, ref.id)
        elseif ref.sku then p, err = product_repo.by_sku(db, catalog.catalog_id, ref.sku) end
        if err then return nil, err end
        if not p or p.state ~= "live" then return nil, invalid("item " .. i .. ": product not found") end
        if item.expect_version ~= nil and item.expect_version ~= p.version then
            return nil, errors.new({ kind = errors.CONFLICT, message = "product changed",
                details = { code = "version_conflict", product_id = p.product_id, index = i,
                    expect_version = item.expect_version, version = p.version } })
        end
        for _, list in ipairs({ item.set or {}, item.clear or {}, item.unset or {} }) do
            for _, e in ipairs(list) do
                local attr = compiled.attributes[e.attr]
                if not attr then return nil, invalid("item " .. i .. ": unknown attribute " .. tostring(e.attr)) end
                if #compiled.aspects[attr.aspect].write_sources > 0 then
                    return nil, invalid("item " .. i .. ": " .. attr.code .. " is written only by its sources")
                end
            end
        end
        items[i] = { product = { id = p.product_id }, status = item.status,
            set = item.set and #item.set > 0 and item.set or nil,
            clear = item.clear and #item.clear > 0 and item.clear or nil,
            unset = item.unset and #item.unset > 0 and item.unset or nil }
        base[p.product_id] = p.version
    end
    return { items = items, base = base }, nil
end

return M
