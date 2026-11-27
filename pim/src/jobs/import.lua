-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local defaults=require("defaults")
-- Imports run as the captured requesting administrator under a leased one-shot job.
local work=require("work")
local import_repo = require("import_repo")
local database = require("database")
local budget=require("budget")
local component=require("component")
local types = require("types")
local M={}
function M.batch(input:{catalog_id:string}): (types.JobBatchResult?, error?)
    local _,err=component.validate_access(input.catalog_id,component.ACCESS.ADMIN)
    if err then return nil,err :: error end
    local done,berr=work.batch(input.catalog_id)
    if berr or done==nil then return nil,berr end
    return {done=done},nil
end
type Input = types.JobInput<{ catalog_id: string, request_id: string }>

function M.run(input: Input): (types.SelfCompleted | types.JobBatchResult | nil, error?)
    local job,payload=input.job,input.payload
    if not job or not payload then return nil,errors.new({kind=errors.INVALID,retryable=false,message="import job is malformed",details={code="import_job_invalid"}}) end
    local operating, oerr = database.with_db(function(ex)
        return defaults.catalog_policy(ex, payload.catalog_id)
    end)
    if oerr or not operating then return nil,oerr end
    local deadline,derr=budget.deadline(job.deadline)
    if derr or not deadline then return nil,derr end
    local task, terr = database.with_db(function(db)
        return import_repo.get(db, payload.catalog_id)
    end)
    if terr then return nil, terr end
    if not task or task.request_id~=payload.request_id or task.done==1 then return {done=true},nil end
    return budget.run(job, deadline, operating, task.identity, "kickside.pim.jobs:import_batch",
        "kickside.pim.jobs:import", payload, { done = true })
end
return M
