-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Release reads: current publications protect immutable snapshots; unreferenced
-- releases expire after the catalog audit window.
local consts = require("consts")
local release_repo = require("release_repo")
local failure = require("failure")
local jobs = require("jobs")
local codec = require("codec")
local product_repo = require("product_repo")
local release_job_repo = require("release_job_repo")
local access = require("access")
local types = require("types")
local persist_types = require("persist_types")

local M = {}


local function record(r: persist_types.Row): (types.ReleaseRecord?, error?)
    local decoded, err = codec.decode_row(r, { release_id = "text", product_id = "text", version = "int", generation = "int", hash = "text", seq = "int", created_at = "text", snapshot = "json", channels = "json" })
    if err or not decoded then return nil, err end
    r = decoded
    local snap: types.Snapshot = r.snapshot :: types.Snapshot
    local channels: { string } = r.channels :: { string }
    return { release_id = r.release_id :: string, product_id = r.product_id :: string, version = r.version :: integer,
        generation = r.generation :: integer, snapshot = snap, hash = r.hash :: string, channels = channels,
        seq = r.seq :: integer, created_at = r.created_at :: string } , nil
end

function M.get_release(catalog_id: string, request: types.GetReleaseRequest): (types.GetReleaseResult?, error?)
    local caller, access_err = access.reader(catalog_id)
    if access_err or not caller then return nil, access_err end
    return access.with_snapshot(caller, function(tx: persist_types.Executor, _catalog: types.CatalogState, _dialect: string): (types.GetReleaseResult?, error?)
        local row, err = release_repo.get(tx, catalog_id, request.release_id)
        if err then return nil, err end
        if not row then return nil, errors.new({ kind = errors.NOT_FOUND, message = "release not found", details = { code = "release_not_found" } }) end
        local release, rerr = record(row)
        if rerr then return nil, rerr end
        return { release = release }, nil
    end)
end

local JOB_STATUS: { [string]: types.ModelReleaseStatus } = {
    pending = "queued", running = "running", done = "done", dead = "failed", cancelled = "cancelled",
}

function M.get_model_release(catalog_id: string, request: types.ModelReleaseRequest): (types.ModelReleaseResult?, error?)
    local caller, access_err = access.reader(catalog_id)
    if access_err or not caller then return nil, access_err end
    return access.with_snapshot(caller, function(tx: persist_types.Executor, _: types.CatalogState, _dialect: string): (types.ModelReleaseResult?, error?)
        local task, err = release_job_repo.get(tx, catalog_id, request.request_id)
        if err or not task then return nil, err end
        local status: types.ModelReleaseStatus = "done"
        if task.done ~= 1 then
            -- Release tasks and their Jobs rows are enqueued in the same database.
            local states, jerr = jobs.get_job_statuses_tx(tx :: persist_types.Transaction, { task.job_id })
            if jerr then return nil, jerr end
            local job_status = states and states[task.job_id]
            if not job_status then
                status = "expired"
            else
                local current = JOB_STATUS[job_status :: string]
                if not current then return nil, failure.corrupt("unknown model release job status") end
                status = current
            end
        end
        return { request_id = task.request_id, model_id = task.model_id, job_id = task.job_id, status = status,
            after_product = task.after_product ~= "" and task.after_product or nil }, nil
    end)
end

-- releases(catalog_id, { product, before?, limit? }) lists a product's releases newest first.
function M.releases(catalog_id: string, request: types.ReleasesRequest): (types.ReleasesResult?, error?)
    local caller, access_err = access.reader(catalog_id)
    if access_err or not caller then return nil, access_err end
    local limit = request.limit or consts.LIMITS.page_default
    if limit < 1 or limit > consts.LIMITS.page then return nil, access.invalid("limit must be 1.." .. consts.LIMITS.page) end
    return access.with_snapshot(caller, function(tx: persist_types.Executor, _catalog: types.CatalogState, _dialect: string): (types.ReleasesResult?, error?)
        local ref = request.product
        local p: types.Product?
        local err: error?
        if ref.id then p, err = product_repo.get(tx, catalog_id, ref.id :: string)
        elseif ref.sku then p, err = product_repo.by_sku(tx, catalog_id, ref.sku :: string)
        else return nil, access.invalid("product id or sku required") end
        if err then return nil, err end
        if not p then return nil, errors.new({ kind = errors.NOT_FOUND, message = "product not found", details = { code = "product_not_found" } }) end
        local rows, qerr = release_repo.history(tx, catalog_id, p.product_id, request.before, limit + 1)
        if qerr then return nil, qerr end
        local out: { types.ReleaseRecord } = {}
        for i = 1, math.min(#(rows or {}), limit) do
            local release, rerr = record(rows[i])
            if rerr or not release then return nil, rerr end
            out[i] = release
        end
        local next_seq: integer? = nil
        if #(rows or {}) > limit then next_seq = out[#out].seq end
        return { releases = out, next = next_seq }, nil
    end)
end

return M
