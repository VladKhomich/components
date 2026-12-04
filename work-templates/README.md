<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
# Work Templates

`kickside/work-templates` adds reusable item presets to KickSide Work and
requires Work 0.1.53 or newer. Bind `kickside.work.templates:target_db` to the
same SQLite or PostgreSQL database as `kickside.work:target_db` and
`kickside.work.templates:api_router` to Work's authenticated HTTP router.

In Work Admin, enable `kickside.work.templates:plugin` on a board. A board
administrator publishes a template version: an immutable preset in the pack
starter create shape. Any member who can write to the board creates one item
from an exact version. Archiving a version stops new use and keeps its existing
requests replayable.

| Surface | Use |
| --- | --- |
| `GET /work/boards/{id}/templates` | List the board's active versions and their statically readable defaults. |
| `POST /work/boards/{id}/templates/publish` | Publish with `template_id`, `title`, and a starter create `preset`. Accepts optional `description`, `override_fields`, and `key`. Returns the immutable version. |
| `POST /work/boards/{id}/templates/archive` | Archive the exact `template_id` and `version`. |
| `POST /work/boards/{id}/templates/instantiate` | Create one item from a version under an explicit Work idempotency key. |
| `WorkListTemplates`, `WorkPublishTemplate`, `WorkArchiveTemplate`, `WorkInstantiateTemplate` | The same operations as agent tools; publish and archive require board ADMIN. |

Assign `kickside.work.templates.security:publish` (Work Templates publishing)
to an administrator role with module access. Publish and archive also require
ADMIN on the board. A publish key replays the original version for the same
caller and board while Core Threads retains the publication event.

The HTTP endpoints report request-body read failures with their native error
kind and any supplied details.

A request records the Work command it issues. If a transient Work failure
leaves the command uncommitted, callers and Automation can retry it immediately
with the same key. A committed command replays its result while Work retains
its receipt. After the receipt is pruned, a replay is refused with
`template_replay_unavailable`. Templates
reads Work only through `kickside.work:client` and the plugin feed, and keeps
its own rows keyed by the exact Work attachment id. Disabling the plugin on a
board closes its catalog to new work; deleting the board removes it.
