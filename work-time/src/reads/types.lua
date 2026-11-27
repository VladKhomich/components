-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local access = require("access")
local config = require("config")
local work = require("work")
local time_types = require("time_types")

type Context = {
    admission: access.Admission, settings: config.Config, board: work.Board, names: work.GeneratedNames,
    visibility: work.Condition,
}
type Request = {
    board_id: string, item: string?, from: string?, to: string?, person: string?, sprint: string?,
    group_by: string?, cursor: string?, limit: integer?, sort: string?,
}
type Row = { [string]: unknown }
type Summary = {
    item: string, minutes: integer, entry_count: integer, original_minutes: integer?, remaining_minutes: integer?,
    over_estimate: boolean,
}
type Worklog = { id: string, item: string, person: string, person_name: string?, work_date: string,
    minutes: integer, version: integer, sprint: string?, note: string?, can_edit: boolean }
type Listing = { entries: { Worklog }, cursor: string? }
return { Context = Context, Request = Request, Row = Row, Summary = Summary,
    Group = time_types.Group, Report = time_types.Report, Worklog = Worklog, Listing = Listing }
