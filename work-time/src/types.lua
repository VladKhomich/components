-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
type Create = { board_id: string, item: string, minutes: integer, work_date: string, key: string, note: string? }
type Edit = { board_id: string, id: string, expected_version: integer, minutes: integer?, work_date: string?, note: string? }
type Delete = { board_id: string, id: string, expected_version: integer }
type Result = { id: string, version: integer, replayed: boolean? }
type Entry = {
    id: string, item_id: string, person_id: string, version: integer, minutes: integer,
    work_date: string, sprint_id: string?, note: string?,
}
type Position = { board_id: string, attachment_id: string }
type Group = {
    board_id: string, sprint: string?, person: string?, person_name: string?, week: string?,
    entry_count: integer, minutes: integer, original_minutes: integer?, points: number?,
}
type Report = {
    coverage: string, groups: { Group }?, cursor: string?, direct_minutes: integer?, subtree_minutes: integer?, subtree: "unavailable"?,
    entry_count: integer?, original_minutes: integer?, remaining_minutes: integer?, over_estimate: boolean?,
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
type SummaryResult = { items: { Summary } }
type Worklog = { id: string, item: string, person: string, person_name: string?, work_date: string,
    minutes: integer, version: integer, sprint: string?, note: string?, can_edit: boolean }
type Listing = { entries: { Worklog }, cursor: string? }
type TimeContext = {
    rounding_minutes: integer, entry_visibility: string, min_date: string, max_date: string,
    can_log: boolean, capabilities: { sprints: boolean },
}
type TimeClient = {
    create: (TimeClient, unknown) -> (Result?, error?),
    edit: (TimeClient, unknown) -> (Result?, error?),
    delete: (TimeClient, unknown) -> (Result?, error?),
    list: (TimeClient, unknown) -> (Listing?, error?),
    totals: (TimeClient, unknown) -> (Report?, error?),
    summary: (TimeClient, unknown) -> (SummaryResult?, error?),
    context: (TimeClient, unknown) -> (TimeContext?, error?),
}

return { TimeClient = TimeClient, Group = Group, Report = Report, Create = Create, Edit = Edit, Delete = Delete, Result = Result, Entry = Entry,
    Position = Position, Request = Request, Row = Row, Summary = Summary, SummaryResult = SummaryResult,
    Worklog = Worklog, Listing = Listing, TimeContext = TimeContext }
