-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local resolve = require("resolve")
local text = require("text")
local work = require("work")

local function resolve_text(request: work.SearchRequest): (work.SearchMatch?, error?)
    return resolve.resolve_ids(request, text.TEXT)
end

local function resolve_key(request: work.SearchRequest): (work.SearchMatch?, error?)
    return resolve.resolve_ids(request, text.KEY)
end

return { resolve_text = resolve_text, resolve_key = resolve_key }
