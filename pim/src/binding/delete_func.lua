-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Catalog teardown commits one page and transfers remaining work to retention.
local ctx = require("ctx")
local access = require("access")
local database = require("database")
local maintenance_repo = require("maintenance_repo")
local cleanup = require("cleanup")
local persist_types = require("persist_types")
local M = {}
type Result = { success: boolean, error: error? }
function M.delete(): Result
    local catalog_id = ctx.get("component_id")
    if type(catalog_id) ~= "string" or catalog_id == "" then
        return { success = false, error = errors.new({ kind = errors.INVALID, message = "component_id required", details = { code = "component_id_required" } }) }
    end
    local aerr = access.delete(catalog_id)
    if aerr then return { success = false, error = aerr } end
    local done, err = database.with_tx("catalog delete", function(tx: persist_types.Executor, dialect: string): (boolean?, error?)
        local page, cerr = maintenance_repo.teardown_page(tx, dialect, catalog_id, 500)
        if cerr or not page then return nil, cerr end
        local _, qerr = maintenance_repo.enqueue_cleanup(tx, catalog_id, page.done)
        if qerr then return nil, qerr end
        return page.done, nil
    end)
    if err then return { success = false, error = errors.wrap(err, "catalog delete") } end
    if done then
        local rerr = cleanup.report(catalog_id)
        if rerr then return { success = false, error = rerr } end
    end
    return { success = true }
end
return M
