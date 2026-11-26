-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")

type Values = { minutes: integer, work_date: string, sprint_id: string?, note: string? }
type Created = Values & { entry_id: string, item_id: string, person_id: string, request_hash: string, created_on: string }
type Deleted = { entry_id: string, version: integer }
type Edited = Values & Deleted

local M = {
    Created = Created, Edited = Edited, Deleted = Deleted,
    CREATED = "kickside.work.time.events:worklog.created",
    EDITED = "kickside.work.time.events:worklog.edited",
    DELETED = "kickside.work.time.events:worklog.deleted",
}

function M.subject(entry_id: string): string
    return "worklog/" .. entry_id
end

function M.created(entry: types.Entry, request_hash: string, created_on: string): Created
    return {
        entry_id = entry.id, item_id = entry.item_id, person_id = entry.person_id,
        minutes = entry.minutes, work_date = entry.work_date, sprint_id = entry.sprint_id, note = entry.note,
        request_hash = request_hash, created_on = created_on,
    }
end

function M.edited(after: types.Entry): Edited
    return {
        entry_id = after.id, version = after.version, minutes = after.minutes, work_date = after.work_date,
        sprint_id = after.sprint_id, note = after.note,
    }
end

function M.deleted(before: types.Entry): Deleted
    return { entry_id = before.id, version = before.version + 1 }
end

return M
