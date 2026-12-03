<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
# Work Time

`kickside/work-time` adds time tracking to KickSide Work and requires Work
0.1.52 or newer and `kickside/execution`. Bind
`kickside.work.time:target_db` to the same SQLite or PostgreSQL database as
`kickside.work:target_db`. Bind `kickside.work.time:api_router` to Work's
authenticated HTTP router. Work Time can be enabled on a board without Planning
or Search.

The item summary returns direct minutes and estimate fields in one batch.
Item totals include live descendants when Work gives the caller hierarchy
access. For other callers, Time returns direct minutes with
`subtree: "unavailable"`. Timesheet reports support board, person by week and
sprint selectors. CSV uses the same authorization and pagination as the report.
Sprint totals can use Planning membership across an index rebuild and require
a fresh report after a Work content change.
Worklog lists default to oldest first. Set `sort=newest` to reverse the order.
Report continuation tokens are encrypted and each page checks current access.
The `kickside.work.time:encryption_key` requirement selects the host
environment variable for continuation tokens and defaults to `ENCRYPTION_KEY`.
The `time.context` method and `GET /work/boards/{board}/time/context` return
effective rounding, entry visibility, and inclusive UTC date bounds. Pass
`item` to check logging eligibility for a specific visible, live item.
`capabilities.sprints` reports whether the optional sprint reference contract
can be opened. Individual sprint reports still check board and sprint access.

In Work Admin, enable `kickside.work.time:plugin` and select the existing item
types that accept time. Work reviews and applies the schema change. Time adds
the optional, indexed and tracked `time_original_minutes` and
`time_remaining_minutes` fields to those types. The item audience can read both
fields. Work owns their edits and versions. Resolve the removal of a type with
saved estimates through Work's schema review.

| Setting | Default | Effect |
| --- | --- | --- |
| `item_types` | `[]` | Existing item type IDs that accept worklogs and estimates. |
| `rounding_minutes` | `1` | Round new durations to the nearest 1, 5, 15 or 30 minutes, with ties up and a minimum of one increment. |
| `entry_visibility` | `all` | With `self`, readers see their own entries in timesheets and CSV. Board administrators can also see others' entries. Any item reader can see its totals, badges and filters. |

Time's storage is keyed by the exact Work attachment ID. The direct totals
hold only time logged on the item. The daily table groups minutes and entry
counts by item, person, work date and optional sprint. Its empty sprint ID
represents unallocated time. Dates use ISO calendar days in UTC. A worklog
mutation requires WRITE on both the board and its Time attachment. Create and
edit accept up to 525,600 minutes, before rounding. Worklog facts use the
item's ledger version. If a concurrent write changes that version, Time
returns retryable `time_item_changed`.

Creation keys replay the original creation result while the fact is retained
in the attachment's 400-day event window. The attachment's raw events and
receipts require ADMIN. Attachment and item fences are kept separately from
aggregates, so cleanup can drop empty aggregate buckets.

`time.over_estimate` signals changes to over-estimate state observed by the
projection on boards with board-wide item visibility, so a crossing that
reverts between observations may emit no event and automations can query the
over-estimate filter for the current state.

## Access

Work Time member access covers the Time HTTP API and Time-backed views in
Work. Administrators assign the separate `kickside.work.time.security:tool_access`
policy (Work Time tools) to members who use the agent or MCP tools. The tools
check the same board and attachment permissions as HTTP.

## Limits

The cross-plugin provider policies (`sprint_reference_providers`, `estimate_fields_providers`) stay declared when the other plugin is not installed, because the runtime rejects a missing provider group before the caller can handle its absence.
Work Time returns sprint reference authorization errors from worklog writes and sprint reports.
