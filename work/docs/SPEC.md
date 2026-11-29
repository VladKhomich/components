<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
# Work specification

## Board UI binding

A UI module registers a `registry.entry` with `meta.type: kickside.work.ui.app`, a title, an icon, and one destination. Use `meta.page` for a local board-route prefix or `meta.component` for a web component tag. Append a slash and the encoded board component ID to the page route, or pass the ID to the component as its `board` property. An optional `meta.packs` list names suitable Work pack IDs for consumers that present UI and pack choices. Grant registry discovery for the entry to the users who can bind boards to it.

`board.create` and `WorkCreateBoard` accept an optional `ui_app` registry entry ID. A pack can preset it with `data.ui_app` and an explicit creation argument takes precedence. Applying or updating a pack on an existing board leaves its binding in place. Board ADMIN can set `ui_app` with `board.update` or `WorkUpdateBoard`, or clear the setting with an empty string. Work validates new bindings against registered UI apps before any write. Existing unbound boards can be assigned a UI through the same update command.

`board.list`, `WorkListBoards`, and `GET /work/boards` expose each readable board’s optional `ui_app` ID. Pass that ID as `ui_app` to filter discovery before pagination. Follow `next` with the same filter. Discovery uses Component’s READ-filtered metadata query. Pass `include_counts: false` (HTTP `include_counts=false`) to return board metadata and access without reading items. The default includes exact caller-visible item counts. Pagination uses Component’s offset within the readable, filtered directory.

`GET /work/packs` returns the caller-visible pack catalog and `data.can_create_board`. The flag requires both access to `POST /work/boards` and `work.board.create` on `kickside.work.binding:board`. The Work administration policy grants both. The flag describes the caller's root board creation capability. Pack readiness, selected version and creation inputs are checked by the create command. To create from a pack without sample items, pass its exact ID and version, `starter: false`, an idempotency key, and `declaration.key_prefix` if supplied. Replay the same request and key after an uncertain result.

## Plugin extensions

Use the plugin guide for discovery, schema and field ownership, configuration and lifecycle, projections, and the consumer slot protocol. [Building a Work plugin](PLUGINS.md)

## Work queries and saved views

Renaming a saved view requires its personal owner or board ADMIN. Saving a definition requires view WRITE and admission to its board selection. If save includes a title, the rename authority applies as well. Work saves the new title and definition in one component transaction.

`kickside.work:view` creates, lists, reads, saves, renames, deletes and runs saved views. Shared views are owned by the anchor board and placed beneath it. Personal views sit at root with a direct owner grant. Work checks view ownership or live board ADMIN before using its registered view grant for rename and deletion. Personal definitions require the viewer’s own view and board READ. Deletion requires the personal owner or board ADMIN and reports `deleted` or `in_progress` while component cleanup completes. Lists page in creation order under the caller's read access. The binding is `kickside.work.binding:view` and its class is `kickside.work:view`.

- Single-board flat items use the top-level `after` cursor. Keep the selection and order. A saved grouped view also returns a flat item page. Continue it with `after` and flat arguments such as `limit` and `min_seq`.
- Single-board groups use `group_after`. Keep the board, viewer, generation, selection and grouping. Send `group_limit` and `measures` on the first grouped request and subsequent group pages.
- Items within a group or subgroup use that bucket's `after` cursor. Run a flat query filtered to the bucket using the same item order.
- Cross-board flat items use `cross_after`. Keep the original selection, viewer authority, filters and sort. Restart without the cursor if the selection, authority or schema invalidates it.

Pass each returned cursor unchanged and use one continuation mode per request. Single-board queries support up to three sort keys, nulls last, and `min_seq` as a minimum committed sequence. Group pages follow the group keys with missing keys last. `group_limit` defaults to 200 and accepts 1 through 200. Two-level pages spend that limit on subgroups. A parent that spans pages repeats with its full count and measures. Each call reads a committed snapshot and reports `as_of`. A read waiting on a needed index omits groups and `group_after`. Inspect `reindexing` before using the result.

Use `as_of` to compare board reads, identify the event position, and set command head preconditions. Index backfill makes indexed selections available without advancing the board thread.

Single-level queries with no selection filter or plugin scope seek past the previous group key when an existing index covers the group key and item ID. Inspected rows spend the read allowance before visibility is applied. The separately capped top-level item page keeps its requested order. The group page returns the requested number of complete groups or reaches the end of the selection. Two-level and other group shapes produce exact results when their candidate selection fits the allowance. A group page over its allowance returns `incomplete: true` and `group_limited: true` and omits groups and `group_after`.

Grouped queries and saved-view runs accept up to four sums with unique IDs in `measures`. A sum uses `{ id, op: "sum", field }` and requires board-wide READ on an indexed scalar `int` or `dec` field. Counts and sums cover the same caller-visible, filtered rows. Totals are exact base-ten strings, including totals beyond JSON's safe integer range. Cleared and absent values contribute nothing. A measure with no values is `null`.

A saved view can select up to 50 distinct boards or use `view.boards: "readable"`, expanded for the current viewer on every run. Create and save validate compatible filters, columns, scopes and one indexed sort key across the selection. Cross-board queries are flat and use a single sort key. Get and run require READ on the anchor and selected boards. When a selected board becomes inaccessible, those methods return a generic access denial. The anchor list returns only `view_id`, `board_id` and `status: "unavailable"` for that entry and advances its continuation. Work stores the selection expression and runs under the viewer's live authority.

## Item write invariants

Atomic Apply can carry the `expected_generation` returned by Get Schema. A schema change before commit returns `generation_changed`. Intervening item writes leave the schema generation intact. With a command key, `replay_only: true` returns the original result for the same request if its receipt is still replayable. A missing or pruned receipt returns `replay_unavailable` and writes no events.

Omit `parent_types` or use an empty list for a root-only item type. A nonempty list allows the listed item type IDs as parents. Include JSON `false` to also allow top-level placement. For example, `["root", false]` allows a parent item whose type ID is `root` and also allows the item at the top level. Creating or reparenting an item at root when its type requires a parent returns `parent_required` on `parent`.

A state’s `require` list applies on entry and after ordinary edits settle. Work checks the item’s resulting state and each active parallel region in the item’s process generation. A missing value returns `required_field` on the corresponding field. An edit that leaves a state may clear a field that the resulting states no longer require.

Work runs state invariants when planning an item write. The event records any findings, including guard outages, and replay restores those findings from the event. When a rollup changes another item, the advance job checks that item under the board execution identity. A changed finding list produces an internal `item.checked` event and preserves the item’s edit version.

Comment bodies hold up to 64 KiB. Other text in a Work event holds up to 128 KiB per string. A serialized body holds up to 3 MiB, including attribution and receipts. Work rejects larger events with `event_too_large` before handing the write to Threads.

An item reference field can declare `config.item_type` as the target item type ID and `config.item_states` as the allowed target state IDs. Work checks each written reference after resolving its live, visible target, including targets on another board. A type or state mismatch returns `invalid_reference` on the field. State restrictions govern new assignments. Existing references remain when their target transitions.

Directed relations can declare `from_types` and `to_types` as nonempty lists of item type IDs. Source types are declared on the owning board. Target types are matched against the live, visible item after resolving its destination board and any move aliases. An omitted list allows any type at that endpoint. A link with a mismatched endpoint returns `relation_source_type` on `item` or `relation_target_type` on `target`. Symmetric relations omit the directional lists. Work refuses changes to endpoint lists while the relation has links, using the existing relation shape check.

Move alias resolution follows up to 32 redirects. Moves redirect retained aliases to the new destination. If a chain still exceeds the limit, resolution returns `key_alias_hop_limit`.

A cross-board move admits at most 5,000 live subtree items and 5,000 outgoing relation edges. Planning returns `move_edge_limit` before preparing destination operations when the source selection exceeds the edge allowance. Mapped links use the ordinary endpoint validation.

A transition with `people: false` is reserved for the process engine and board ADMIN force. A direct named transition without force receives `unknown_transition`. Stage reports and state timers can take that route. When `people` is omitted, discovery hides stage outcome routes, while an otherwise eligible non-automatic route still accepts a direct call by name.

A manual transition can declare an active plugin's `preparer` binding on `kickside.work:transition_preparer`. Submit one transition op with `input`, an atomic command key, and the expected board head. Work invokes the binding under the caller before opening the apply snapshot. A preparer returns additional operations, which Work applies with the transition in one batch under ordinary item and field access checks. The operation's input is limited to 65,536 canonical bytes. Bulk and direct transitions without preparation refuse these routes.

Planning uses a caller-bound preview to close sprints. Milestones use an ordinary transition. Closing a sprint rolls only unfinished live membership into the chosen destination or the backlog.

## Agent pipelines

The Agent Queue pack declares `claimant` and `claim_expires_at` as `transition_only` fields, so ordinary edits cannot change or clear them. `claim` enters the claimed state with both fields present. `renew` re-enters that state on a new visit. Its `at_field` timer has `future: true`, requiring the deadline to be later than the visit's entry time. Expiry releases the current visit and clears both fields. Workers cooperate under board WRITE and use the version from their last successful mutation as `expect_version` for their next mutation. A superseded version yields `version_mismatch`.

WorkReport and WorkApply use the same report rules. A checkpoint supplies `kind: progress` and a `progress` object, omits `outcome` and `outputs`, and requires a command key. WorkApply takes the key on its batch. A terminal report supplies `outcome` (`passed`, `failed`, or `canceled`), omits `kind`, and can include `outputs` and a final `progress` object. WorkReport returns a request error for invalid report forms. WorkApply returns the same code and message in the operation's findings.

Both forms require the active visit and attempt. The latest progress is limited to 65,536 canonical JSON bytes. A `stage.progressed` fact leaves the attempt running with its current deadline. Terminal reports preserve the checkpoint when they omit progress, and terminal outputs use an independent size limit.

The Wait for Work item Block matches a single live item state under board and item READ. Observing a live item in a parallel state returns `INVALID/work_wait_parallel_unsupported`. It checks the item when the Block starts and after commits to the board's projection. The optional input cursor can carry a previous wait's position. Each invocation starts from the current projection. The Block returns `matched` with the item id, state and version, or `timed_out`. Both outcomes carry the unfiltered feed head from the latest item read, with the caller's access stamp and current retention floor. A wait lives for the current Block invocation.

## Work Templates

### Template catalog

A board with `kickside.work.templates:plugin` keeps up to 128 immutable template versions in its plugin attachment. Each version holds one Work create preset and the field codes that callers may override. Board ADMIN publishes and archives versions. Board READ lists active versions and exposes only defaults visible under current field and item access. Board WRITE instantiates an exact version with an explicit key, subject to current schema and create admission. After checking the caller's live board WRITE, Work checks the principal-bound receipt against the original template ID, version and overrides. Matching receipts replay through archive, catalog expiry and attachment teardown while the Work receipt remains within the board's event window. Fresh creates require an active catalog version.

Install `kickside/work-templates` with its own `target_db` and authenticated `api_router` requirements. Templates stores the catalog and the exact apply requests it submits. Work validates new creates against the published schema generation. Templates resubmits an exact request with `replay_only` to recover its Work receipt.

Use `GET /work/boards/{id}/templates` to list active versions, then `POST /work/boards/{id}/templates/instantiate` with `template_id`, `version`, `key`, and optional `overrides`. The endpoints use the authenticated Templates router and the Work Templates member policy. They call the Templates contract as the request actor and return the standard Work HTTP envelope.

### Recurring tasks

Use Automation's standard installation for `kickside.automation.recurring:task` with the board as its parent. Component placement requires board WRITE. Automation runs each occurrence as the installer and owns scheduling, run-now, pause, resume, and reconfiguration. The `kickside.work.templates:recurring` action pins a board, template ID, and exact version. It submits a Work create under the installer's current access with a key derived from the automation origin and occurrence identity. An operator replay without retained Work receipt evidence returns `template_replay_unavailable`.

Component returns `CONFLICT` when the board delete request finds a live recurring task placed under the board. To delete a board, delete or move its recurring tasks first.
