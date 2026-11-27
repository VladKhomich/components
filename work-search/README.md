<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
# Work Search

Work Search adds lexical issue search to Work on SQLite and PostgreSQL. It requires
`kickside/work` 0.1.49 or newer and `kickside/search-index` 0.1.4 or newer. Install
`kickside/work-search` and bind `kickside.work.search:target_db` to a SQL database
with SQLite FTS5 or PostgreSQL full-text search support. Search can use a
database separate from Work, including for boards with item visibility rules.

The `kickside.work.search:issue_board` pack activates `kickside.work.search:plugin`
and adopts `kickside.work.search:text`. On an existing board, use Work's schema
plan and apply operations to activate the plugin and adopt one scope:

- `kickside.work.search:text` indexes the current issue key and the plain-text
  `title` and `description` field codes. Both fields must be readable by every
  board reader.
- `kickside.work.search:key` indexes issue keys for boards with missing or
  restricted text fields.

Use WorkFindItems or `board.query` with `{ "where": { "match": "search text" } }`.
Combine `match` with ordinary Work filters and pass the returned Work cursor to
the next query. Search ranks a bounded lexical candidate window and checks the
candidates against current Work item revisions in batches under the caller.
Work filters and orders the verified IDs. Search stops at 2,500 candidates or
1,000 verified matches per resolver call. If verification stops early, the
response includes the verified results and `incomplete: true`. A narrower
search can return a complete result. Exact issue keys are case-insensitive.

Enable the Search traits with `kickside.work.search.security:tool_access` and
grant the associated Work tools independently. Work enforces board
administration on schema and pack changes.

Search returns `search_indexing` while the current schema's index builds.
`board.plugin_context` reports the projection's lifecycle and cursor. A parked
worker returns `search_unavailable`. If the board changes during verification,
Search returns the retryable `search_snapshot_changed` error.
Search stores live lexical rows and feeds' continuation positions. It keeps a
serving generation and space for one replacement, drains old rows in bounded
pages, and does not store search queries or hit history.
