-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local failure = require("failure")
-- One-shot import progress and each exact next command survive process loss.
local database = require("database")
local catalog_repo = require("catalog_repo")
local product_repo = require("product_repo")
local product_commands=require("product_commands")
local schema_commands=require("schema_commands")
local jobs=require("jobs")
local execution_identity=require("execution_identity")
local values=require("values")
local references=require("references")
local input = require("input")
local portable = require("portable")
local threads = require("threads")
local consts = require("consts")
local clock = require("clock")
local term_line=require("term_line")
local defaults=require("defaults")
local fs=require("fs")
local json=require("json")
local hash=require("hash")
local types=require("types")
local persist_types = require("persist_types")
local import_repo=require("import_repo")
local component=require("component")
local failure=require("failure")
local error_envelope=require("error_envelope")
local writer = require("writer")
local M={}

function M.start(catalog_id: string, storage: fs.FS, args: types.PortableArgs): (types.IdMap?, error?)
    local client, open_err = threads.open()
    if open_err or not client then return nil, open_err end
    local _, thread_err = threads.ensure(client, { component_id = catalog_id, impl_id = consts.CATALOG_IMPL,
        thread_class = consts.THREAD_CLASS })
    if thread_err then return nil, errors.wrap(thread_err, "thread") end

    local base = args.path .. "/data/"
    local decoded, decode_err = input.object(storage, base .. "schema.json")
    if decode_err or not decoded then return nil, decode_err end
    local declaration = decoded :: types.Declaration
    -- The target assigns attribute ids and resolves plugin schemas.
    for _, aspect in ipairs(declaration.aspects or {}) do
        for _, a in ipairs(aspect.attributes or {}) do a.id = nil end
    end
    for _, entry in pairs(declaration.plugins or {}) do entry.schema = nil end
    local configs: { [string]: types.JsonObject } = {}
    if #(declaration.plugins or {}) > 0 then
        local config, err = input.object(storage, base .. "plugin-configs.json")
        if err or not config then return nil, err end
        configs = config :: { [string]: types.JsonObject }
    end

    local database_id, db_err = database.db_id()
    if db_err or not database_id then return nil, db_err end
    local identity, identity_err = execution_identity.capture()
    if identity_err or not identity then return nil, identity_err :: error? end
    local request_id = tostring(hash.sha256(catalog_id .. "\0" .. args.storage_id .. "\0" .. args.path))
    local task, admission_err = database.with_tx("import admission", function(tx: persist_types.Executor, dialect: string): (types.ImportWork?, error?)
        local fence_err = component.fence(tx, catalog_id, database_id)
        if fence_err then return nil, fence_err end
        local prior, prior_err = import_repo.get(tx, catalog_id, dialect)
        if prior_err then return nil, prior_err end
        if prior then
            if prior.request_id ~= request_id then return nil, failure.invalid("catalog already has another import", { code = "import_conflict" }) end
            return prior, nil
        end
        local populated, product_err = product_repo.populated(tx, catalog_id)
        if product_err then return nil, product_err end
        if populated then return nil, failure.invalid("a new import needs an empty catalog", { code = "import_conflict" }) end
        local job, job_err = jobs.enqueue_tx(tx :: persist_types.Transaction, dialect, {
            namespace = "pim", scope = "import", key = request_id, max_attempts = 5,
            owner_locator = { kind = "component", id = catalog_id }, job_type = "kickside.pim.jobs:import",
            immutable_payload = { catalog_id = catalog_id, request_id = request_id },
        })
        if job_err or not job then return nil, job_err end
        local position: types.ImportPosition = { phase = "schema", file = 1, offset = 1, after = "" }
        local frozen: types.FrozenImport = { method = "schema", request = { declaration = declaration, plugin_configs = configs,
            idempotency = { namespace = "import", key = request_id .. ":schema" } }, mappings = {},
            next = { phase = "terms", file = 1, offset = 1, after = "" } }
        local work: types.ImportWork = { catalog_id = catalog_id, request_id = request_id, storage_id = args.storage_id,
            path = args.path, identity = identity :: types.JsonObject, position = position, batch = frozen :: types.FrozenImport?, job_id = job.id :: string, done = 0 }
        local _, err = import_repo.insert(tx, work)
        if err then return nil, err end
        return import_repo.get(tx, catalog_id)
    end)
    if admission_err or not task then return nil, admission_err end

    local operating, policy_err = database.with_db(function(ex)
        return defaults.catalog_policy(ex, catalog_id)
    end)
    if policy_err or not operating then return nil, policy_err end
    local deadline = clock.deadline(operating.command_deadline_ms * 5)
    for _ = 1, operating.job_batches do
        if clock.passed(deadline) then break end
        local done, batch_err = M.batch(catalog_id)
        if batch_err then
            local _, wake_err = jobs.wake_job(task.job_id, { control = true, ensure_due = true })
            if wake_err then return nil, errors.wrap(wake_err, "import wake after " .. tostring(batch_err)) end
            return nil, batch_err
        end
        if done then return M.result(catalog_id, args.id_map) end
    end
    local _, wake_err = jobs.wake_job(task.job_id, { control = true, ensure_due = true })
    if wake_err then return nil, wake_err end
    return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "import continues in its durable job",
        details = { code = "import_pending", job_id = task.job_id } })
end

-- Offset is one plus the next byte to consume; read-ahead is never checkpointed.
local function term_page(storage: fs.FS,path: string,offset: integer,BATCH:integer): ({types.ApplyItem}?,integer?,boolean?,error?)
    local file,oerr=storage:open(path,"r")
    if oerr or not file then return nil,nil,nil,oerr end
    local rows:{types.ApplyItem}={}
    local cursor,payload,lines,read_bytes=offset,0,0,0
    local buffer=""
    local eof=false
    local _,err=file:seek("set",offset-1)
    while not err and lines<BATCH and cursor-offset<term_line.BYTES do
        local newline=buffer:find("\n",1,true)
        if not newline and not eof then
            if read_bytes>=term_line.BYTES then
                if cursor==offset then err=term_line.too_large() end
                break
            end
            local chunk,rerr=file:read(math.min(16384,term_line.BYTES-read_bytes))
            if rerr and not errors.is(rerr,errors.NOT_FOUND) then err=rerr;break end
            if not chunk or chunk=="" then eof=true else buffer=buffer..chunk;read_bytes=read_bytes+#chunk end
        else
            if buffer=="" and eof then break end
            local length=newline or #buffer
            local line=newline and buffer:sub(1,newline-1) or buffer
            if line:match("%S") then
                local berr=portable.structure(line)
                if berr then err=berr;break end
                local decoded,jerr=json.decode(line)
                if jerr then err=jerr;break end
                if type(decoded)~="table" then err=failure.invalid("import term must be an object");break end
                local term=decoded :: types.ExportedTerm
                -- Bound normalized JSON too, since an external file may use
                -- different escapes. Apply framing adds only a few bytes per row.
                local encoded,eerr=term_line.encode({vocabulary=term.vocabulary,code=term.code,
                    labels=term.labels,parent=term.parent,retired=term.retired})
                if eerr or not encoded then err=eerr;break end
                if payload+#encoded>term_line.BYTES then break end
                payload=payload+#encoded
                rows[#rows+1]={term={vocabulary=term.vocabulary,code=term.code},
                    labels=term.labels,parent=term.parent,retired=term.retired}
            end
            lines=lines+1
            cursor=cursor+length
            buffer=buffer:sub(length+1)
        end
    end
    err=error_envelope.cleanup(function() return file:close() end,err,"close import term file")
    if err then return nil,nil,nil,err end
    return rows,cursor,eof and buffer=="",nil
end

local function entry(v:types.ExportedValue): types.ValueEntry return {attr=v.attr,ctx=v.ctx,value=v.value,source=v.source} end
local function prepare(work:types.ImportWork): (types.FrozenImport?,error?)
    local operating, oerr = database.with_db(function(ex)
        return defaults.catalog_policy(ex, work.catalog_id)
    end)
    if oerr or not operating then return nil,oerr end
    local BATCH=operating.import_rows
    local pos=work.position
    local storage,serr=fs.get(work.storage_id)
    if serr or not storage then return nil,serr end
    local base=work.path.."/data/"
    local items:{types.ApplyItem}={}
    local mappings:{types.ImportMapping}={}
    local next_pos:types.ImportPosition={phase=pos.phase,file=pos.file,offset=pos.offset,after=pos.after}
    if pos.phase=="terms" then
        local rows,cursor,done,err=term_page(storage,base.."terms.jsonl",pos.offset,BATCH)
        if err or not rows or not cursor then return nil,err end
        items=rows
        next_pos.offset=cursor
        if done then next_pos={phase="products",file=1,offset=1,after=""} end
    elseif pos.phase=="products" then
        local file=base..string.format("products-%06d.jsonl",pos.file)
        local exists,eerr=storage:exists(file)
        if eerr then return nil,eerr end
        if not exists then return {method="advance",request={},mappings={},next={phase="references",file=1,offset=1,after=""}},nil end
        local rows,rerr=input.products(storage,file)
        if rerr or not rows then return nil,rerr :: error? end
        for n=pos.offset,math.min(#rows,pos.offset+BATCH-1) do
            local p=rows[n] :: types.ExportedProduct
            local set:{types.ValueEntry}={}
            local clear:{types.ValueEntry}={}
            for _,v in ipairs(p.values or {}) do if v.cleared then clear[#clear+1]=entry(v) else set[#set+1]=entry(v) end end
            items[#items+1]={product={sku=p.sku},create={family=p.family,parent=p.parent_sku and {sku=p.parent_sku} or nil},status=p.status,set=set,clear=clear}
            mappings[#mappings+1]={old_id=p.product_id,sku=p.sku,refs=p.refs or {}}
            if #values.canonical(items)>3000000 then
                if #items==1 then return nil,failure.invalid("import product exceeds command budget", { code = "import_chunk_limit" }) end
                table.remove(items);table.remove(mappings);break
            end
        end
        next_pos.offset=pos.offset+#items
        if next_pos.offset>#rows then next_pos.file=pos.file+1;next_pos.offset=1 end
    elseif pos.phase=="references" then
        local _, read_err = database.with_db(function(db): (boolean?, error?)
            local rows,rerr=import_repo.map_page(db, work.catalog_id, pos.after, BATCH)
            if rerr then return nil,rerr end
            local catalog,cerr=catalog_repo.get(db,work.catalog_id)
            if cerr or not catalog then return nil, cerr or failure.catalog_not_initialized() end
            for _, row in ipairs(rows or {}) do
                local set:{types.ValueEntry}={}
                for _,v in ipairs(row.refs) do
                    local attr=catalog.compiled.attributes[v.attr]
                    if not attr or v.value==nil then return nil,failure.invalid("reference attribute is missing", { code = "invalid_reference" }) end
                    local value,verr=values.normalize(attr,v.value)
                    if verr or not value then return nil,verr end
                    local map:{[string]:string}={}
                    for _,occurrence in ipairs(references.collect(attr,value)) do
                        local ref=occurrence.value.ref
                        if ref[1]=="product" then
                            local target,terr=import_repo.map_target(db, work.catalog_id, ref[2])
                            if terr then return nil,terr end
                            if not target then return nil,failure.invalid("reference target is outside this import", { code = "invalid_reference" }) end
                            map[ref[2]]=target
                        end
                    end
                    local remapped=references.map(attr,value,function(ref:types.Ref,_path:string,_vocabulary:string?):types.Ref
                        if ref.ref[1]=="product" then return {ref={"product",map[ref.ref[2]] :: string}} end
                        return ref
                    end)
                    set[#set+1]={attr=v.attr,ctx=v.ctx,value=remapped,source=v.source}
                end
                if #set>0 then
                    items[#items+1]={product={id=row.new_id},expect_version="any",set=set}
                    if #values.canonical(items)>3000000 then
                        if #items==1 then return nil,failure.invalid("import references exceed command budget", { code = "import_chunk_limit" }) end
                        table.remove(items);break
                    end
                end
                next_pos.after=row.old_id
            end
            if #(rows or {})<BATCH and (not rows or not rows[#rows] or next_pos.after==rows[#rows].old_id) then next_pos.phase="done" end
            return true, nil
        end)
        if read_err then return nil, read_err end
    else return nil,failure.corrupt("import phase is invalid","position") end
    local request: types.ApplyRequest = {
        items = items,
        idempotency = { namespace = "import", key = work.request_id..":"..pos.phase..":"..pos.file..":"..pos.offset..":"..pos.after },
    }
    if #items == 0 then return { method = "advance", request = request, mappings = mappings, next = next_pos }, nil end
    return { method = "items", request = request, mappings = mappings, next = next_pos }, nil
end

-- The writer can mutate its request. Keep the frozen batch for the checkpoint comparison.
local function copy_request<Request>(request: Request): (Request?, error?)
    local command, err = json.decode(values.canonical(request))
    if err then return nil, failure.corrupt("cannot decode frozen import request: " .. tostring(err), "batch") end
    return command :: Request, nil
end

function M.batch(catalog_id:string): (boolean?,error?)
    local work, werr = database.with_db(function(db) return import_repo.get(db, catalog_id) end)
    if werr or not work then return nil,werr end
    if work.done==1 then return true,nil end
    if not work.batch then
        local built,berr=prepare(work)
        if berr or not built then return nil,berr end
        local current,ferr=database.with_tx("freeze import command",function(tx:persist_types.Executor,dialect:string): (types.ImportWork?,error?)
            local current,cerr=import_repo.get(tx,catalog_id,dialect)
            if cerr or not current then return nil,cerr end
            if not current.batch and values.equal(current.position,work.position) then
                local _,err=import_repo.freeze(tx, catalog_id, built)
                if err then return nil,err :: error? end
                current.batch=built
            end
            return current,nil
        end)
        if ferr or not current then return nil,ferr end
        work=current
        if not work.batch then return false,nil end
    end
    local frozen = work.batch
    local outcomes:{types.Outcome}={}
    if frozen.method=="schema" then
        local request: types.SchemaRequest = frozen.request
        local command, decode_err = copy_request(request)
        if decode_err or not command then return nil, decode_err end
        local initialized, read_err = database.with_db(function(db)
            return catalog_repo.exists(db, catalog_id)
        end)
        if read_err then return nil, read_err end
        if initialized then
            local _, err = schema_commands.apply_schema(catalog_id, command)
            if err then return nil, err end
        else
            local plan, plan_err = schema_commands.prepare_initial_schema(catalog_id, command)
            if plan_err or not plan then return nil, plan_err end
            local client, open_err = threads.open()
            if open_err or not client then return nil, open_err end
            local commit_err = writer.commit_initial_schema(client, catalog_id, plan)
            if commit_err then return nil, errors.wrap(commit_err, "commit imported catalog schema") end
        end
    elseif frozen.method=="items" then
        local request: types.ApplyRequest = frozen.request
        local command, decode_err = copy_request(request)
        if decode_err or not command then return nil, decode_err end
        local out,err=product_commands.import_items(catalog_id,command)
        if err or not out then return nil,err :: error? end
        for _,outcome in ipairs(out.outcomes) do
            if outcome.outcome~="created" and outcome.outcome~="updated" and outcome.outcome~="unchanged" then return nil,failure.invalid("import item refused: "..values.canonical(outcome), { code = "import_item_refused" }) end
        end
        outcomes=out.outcomes
    end
    local _,aerr=database.with_tx("advance import command",function(tx:persist_types.Executor,dialect:string): (boolean?,error?)
        local current,cerr=import_repo.get(tx,catalog_id,dialect)
        if cerr or not current then return nil,cerr end
        if not values.equal(current.batch,frozen) then return true,nil end
        local mappings = frozen.mappings :: { types.ImportMapping }
        for n, mapping in ipairs(mappings) do
            local id=outcomes[n] and outcomes[n].product_id
            if not id then return nil,failure.corrupt("import outcome lacks product id","product_id") end
            local _, map_err = import_repo.map_insert(tx, catalog_id, mapping, id)
            if map_err then return nil, map_err end
        end
        return import_repo.advance(tx, catalog_id, frozen.next)
    end)
    if aerr then return nil,aerr end
    return frozen.next.phase=="done",nil
end

function M.result(catalog_id:string,id_map:types.IdMap?): (types.IdMap?,error?)
    local ids, err = database.with_db(function(ex)
        return import_repo.map_all(ex, catalog_id)
    end)
    if err or not ids then return nil, err end
    local out = id_map or {}
    out.rows = out.rows or {}
    out.rows.pim_product = ids
    return out, nil
end

return M
