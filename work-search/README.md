<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
# Work Search

Work Search adds lexical issue search to Work on SQLite and PostgreSQL. It requires
`kickside/work` 0.1.49 or newer, `kickside/search-index` 0.1.4 or newer,
`wippy/migration`, and `kickside/contract`. Install
`kickside/work-search` and bind `kickside.work.search:target_db` to a SQL database
with SQLite FTS5 or PostgreSQL full-text search support. Search can use a
database separate from Work, including for boards with item visibility rules.

Use Work's schema plan and apply operations to activate
`kickside.work.search:plugin` and adopt one or both search resolvers.

- `kickside.work.search:text` indexes the current issue key and the plain-text
  `title` and `description` field codes. Both fields must be readable by every
  board reader.
- `kickside.work.search:key` indexes issue keys for boards with missing or
  restricted text fields.

When both resolvers are active, they share one index. The text resolver covers
lexical matches across keys, titles and descriptions. The key resolver looks up
exact issue keys.

Use WorkFindItems or `board.query` with `{ "where": { "match": "search text" } }`.
Combine `match` with ordinary Work filters and pass the returned Work cursor to
the next query. Search ranks a bounded lexical candidate window and checks the
candidates against current Work item revisions in batches under the caller.
Work filters and orders the verified IDs. Search checks up to 2,500 candidates
and returns up to 1,000 verified matches per resolver call. If another verified
hit exceeds the result limit or verification reaches its budget, the response
includes the verified results and `incomplete: true`. A narrower search can
return a complete result. Exact issue keys are case-insensitive.

Enable the Search traits with `kickside.work.search.security:tool_access` and
grant the associated Work tools independently. Work enforces board
administration on schema and pack changes.

Search returns `search_indexing` while the current schema's index builds.
`board.plugin_context` reports the projection's lifecycle and cursor. A parked
worker returns `search_unavailable`. If the board changes during verification,
Search returns the retryable `search_snapshot_changed` error.

A feed worker returns non-retryable `search_attachment_unavailable` when its
attachment is missing or deleting. A concurrent change to a live attachment's
index revision returns retryable `search_projection_changed`.

Search stores live lexical rows and feeds' continuation positions. It keeps a
serving generation and space for one replacement, drains old rows in bounded
pages, and does not store search queries or hit history.

If a database operation and its cleanup both fail, the cleanup error retains
the preceding failure in `details.operation_error`.
