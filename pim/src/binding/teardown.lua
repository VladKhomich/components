-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Core invokes one bounded catalog cleanup page at a time.
local ctx = require("ctx")
local security = require("security")
local time = require("time")
local assets = require("assets")
local component = require("component")
local execution_identity = require("execution_identity")
local failure = require("failure")
local database = require("database")
local maintenance_repo = require("maintenance_repo")
local lifecycle_report = require("lifecycle_report")
local jobs_types = require("jobs_types")
local persist_types = require("persist_types")
local binding_types = require("binding_types")
local M = {}

local function another_page(): binding_types.Result
    return { success = false, error = errors.new({
        kind = errors.CONFLICT, retryable = true, message = "catalog cleanup has another bounded page",
        details = { cleanup_pending = true, needs_continue = true },
    }) }
end

function M.delete(): binding_types.Result
    local catalog_id = ctx.get("component_id")
    if type(catalog_id) ~= "string" or catalog_id == "" then
        return { success = false, error = errors.new({ kind = errors.INVALID, message = "component_id required", details = { code = "component_id_required" } }) }
    end
    local actor = security.actor()
    if not actor then
        return { success = false, error = failure.authentication_required("component deletion requires an actor") }
    end
    if not execution_identity.is_maintenance_key(actor:id()) then
        local _, access_err = component.validate_access(catalog_id, component.ACCESS.DELETE)
        if access_err then
            return { success = false, error = failure.coded(errors.wrap(access_err, "component deletion access"), "component_access_denied") }
        end
    end
    local now = time.now()
    local media, media_err = database.with_db(function(db): (jobs_types.Collected?, error?)
        return assets.collect(db, catalog_id, 10, now:utc():format(time.RFC3339), true)
    end)
    if not media then return { success = false, error = media_err or failure.corrupt("asset cleanup returns no result") } end
    if media.error then return { success = false, error = media.error } end
    if media.deadline_ms then
        if media.deleted > 0 then return another_page() end
        return { success = false, error = errors.new({
            kind = errors.UNAVAILABLE, retryable = true, message = "catalog asset adoption lease is active",
            details = { cleanup_pending = true, wait_for = "asset_adoption",
                retry_after_ms = math.max(1, media.deadline_ms - now:unix_nano() // 1000000) },
        }) }
    end
    if media.more then return another_page() end

    local page, err = database.with_tx("catalog delete", function(tx: persist_types.Executor, dialect: string)
        return maintenance_repo.teardown_page(tx, dialect, catalog_id, 500 - media.spent)
    end)
    if not page then return { success = false, error = err or failure.corrupt("catalog cleanup returns no result") } end
    if not page.done then return another_page() end

    local reported, report_err = lifecycle_report.component_deleted(catalog_id)
    if report_err then return { success = false, error = errors.wrap(report_err, "catalog delete report") } end
    if not reported then return { success = false, error = failure.corrupt("catalog delete report returns no result") } end
    return { success = true }
end
return M
