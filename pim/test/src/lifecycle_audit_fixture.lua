-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types=require("types")
local persist_types = require("persist_types")
local database = require("database")
local json=require("json")
local consts=require("consts")
local M={}
local mode=""
local current: types.CatalogState
local removed=0
local ensured=0
local rebuilt=0
local writes=0
local calls: { string }={}
function M.reset(value: string)
    mode=value; removed=0; ensured=0; rebuilt=0; writes=0
    calls={}
    current={plugin_after="",plugin_state={a={active=value~="missing",generation=2,seq=12,attachment_id="new",config={},lifecycle={state=(value=="revision" or value=="unchanged") and "ready" or "pending"}}}} :: types.CatalogState
    if value == "unchanged" then
        current.plugin_state.a.digest = "current"
        current.plugin_state.a.check_revisions = {}
    end
end
function M.hooks(): string return table.concat(calls,",") end
function M.attached(): error? calls[#calls+1]="attached"; return nil end
function M.detached(): error?
    if mode == "missing" then
        return errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "plugin is missing",
            details = { code = "plugin_cleanup_unavailable" } })
    end
    calls[#calls+1]="detached"
    return nil
end
function M.writes(): integer return writes end
function M.list_system(_input:unknown): ({unknown},error?)
    return {{meta={owner="catalog"},private_context={pim_creation="token",config={}}}},nil
end
function M.proves(_ex: persist_types.Executor, _catalog: string, _id: string, _request: unknown, _token: unknown): (boolean, error?)
    return true, nil
end
function M.set_meta(_id:string,_meta:unknown): (boolean,error?) writes=writes+1;return true,nil end
function M.update(_id:string,_ops:unknown): (boolean,error?) writes=writes+1;return true,nil end
function M.state(): types.PluginIntent return current.plugin_state.a end
function M.counts(): (integer,integer,integer) return removed,ensured,rebuilt end
M.ACCESS={WRITE=2}
function M.validate_access(_id: string,_mask: integer): (boolean,error?) return true,nil end
function M.get(_tx: unknown,_id: string,_dialect: string?): (types.CatalogState?,error?) return current,nil end
function M.with_tx<T>(_what: string,fn: (persist_types.Executor,string)->(T?,error?)): (T?,error?)
    return fn({execute=function() writes=writes+1;return true,nil end} :: persist_types.Executor,"sqlite")
end
function M.load(_id: string): (types.Described?,error?)
    if mode=="missing" then return nil,errors.new({kind=errors.INVALID,retryable=false,message="missing",details={code="unknown_plugin"}}) end
    return {id="a",digest="current",checks={},interface_version=1,attachment="kind",manifest="manifest",config_schema={type="object"},projections={{kind="fold",input="state",revision=2,worker="app:worker",events={}}}} :: types.Described,nil
end

local function registered(revision: integer, start: integer, attachment: string)
    local events: { string } = {}
    for _, event in pairs(consts.EVENTS) do events[#events + 1] = event end
    table.sort(events)
    local inputs: { { type: string } } = {}
    for _, event in ipairs(events) do inputs[#inputs + 1] = { type = event } end
    return { projection = { body = { worker_config = { revision = revision, start_seq = start, config = {}, attachment_id = attachment, input = "state" },
        meta = { worker_ref = "func://app:worker" }, events = { input = inputs } } } }
end

local function client(): unknown
    return {
        release=function()
            if mode=="release_failure" then return nil,errors.new({kind=errors.UNAVAILABLE,retryable=true,message="release failed",details={code="lifecycle_release_failed"}}) end
            return true,nil
        end,
        list_projections=function() return {projections={},projections_has_more=false},nil end,
        prune_boundary=function() return {max_pruned_seq=0},nil end,
        get_projection_cursor=function()
            if mode=="unchanged" then return registered(2,12,"new"),nil end
            if mode=="new_sequence" then return registered(2,11,"new"),nil end
            if mode=="state_revision" then return {projection={id="registration",body=json.encode({worker_config={revision=1,start_seq=12,config={},attachment_id="new",input="state"}})},cursor={last_seq=99,status="active"}},nil end
            if mode=="new_activation" or mode=="revision" then return registered(mode=="revision" and 1 or 2,12,"old"),nil end
            return nil,errors.new({kind=errors.NOT_FOUND,message="absent"})
        end,
        register_projection=function(_self: unknown,r: {reset: boolean?}) ensured=ensured+1; calls[#calls+1]="register"; assert(r.reset or mode~="new_activation","new activation must reset"); return {},nil end,
    }
end
function M.open(): (unknown,error?) return client(),nil end
function M.with_db<T>(fn: (persist_types.Executor) -> (T?, error?)): (T?, error?)
    local db = client() :: persist_types.Executor
    local result, err = fn(db)
    local release_err = database.release(db, err)
    if release_err then return nil, release_err end
    return result, nil
end
function M.ensure(_catalog: string,_plugin: string,_manifest: string,_generation: integer,_kind: string,_title: string?,_config: unknown): (string?,boolean?,error?)
    if mode=="transient" then return nil,nil,errors.new({kind=errors.UNAVAILABLE,retryable=true,message="offline",details={code="attachment_offline"}}) end
    if mode=="deterministic" then return nil,nil,errors.new({kind=errors.INVALID,retryable=false,message="invalid",details={code="attachment_bad"}}) end
    return "new",false,nil
end
function M.remove(id: string, detach: (string) -> error?): error?
    local err = detach(id)
    if err then return err end
    removed=removed+1
    calls[#calls+1]="delete"
    return nil
end
function M.rebuild_plugin(_catalog: string,_plugin: string): (types.CommandResult?,error?)
    rebuilt=rebuilt+1
    return nil,nil
end
function M.confirm(_tx: persist_types.Executor, _id: string): (boolean, error?) return true, nil end
return M
