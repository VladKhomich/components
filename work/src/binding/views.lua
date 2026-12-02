-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local requests = require("requests")
local views = require("views")
local commands = require("commands")
local domain = require("domain")
local M = {}

function M.create(input: unknown): (domain.ViewResult?, error?)
    local err = requests.parse("create", input, "kickside.work:view")
    if err then return nil, err end
    return commands.create(input :: domain.CreateViewRequest)
end

function M.save(input: unknown): (domain.ViewResult?, error?)
    local err = requests.parse("save", input, "kickside.work:view")
    if err then return nil, err end
    return commands.save(input :: domain.SaveViewRequest)
end

function M.rename(input: unknown): (domain.ViewResult?, error?)
    local err = requests.parse("rename", input, "kickside.work:view")
    if err then return nil, err end
    return commands.rename(input :: domain.RenameViewRequest)
end

function M.delete(input: unknown): (domain.DeleteViewResult?, error?)
    local err = requests.parse("delete", input, "kickside.work:view")
    if err then return nil, err end
    return commands.delete(input :: { view_id: string })
end

function M.run(input: unknown): (domain.QueryResult?, error?)
    local perr = requests.parse("run", input, "kickside.work:view")
    if perr then return nil, perr end
    return views.run(input :: domain.RunViewRequest)
end

function M.get(input: unknown): (domain.SavedView?, error?)
    local perr = requests.parse("get", input, "kickside.work:view")
    if perr then return nil, perr end
    return views.get(input :: { view_id: string })
end

function M.list(input: unknown): (domain.ViewList?, error?)
    local perr = requests.parse("list", input, "kickside.work:view")
    if perr then return nil, perr end
    return views.list(input :: domain.ListViewsRequest)
end
return M
