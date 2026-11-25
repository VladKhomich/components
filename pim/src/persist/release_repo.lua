-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local clock = require("clock")
local sql = require("sql")
local values = require("values")
local codec = require("codec")
local failure = require("failure")
local narrow = require("narrow")
local persist_types = require("persist_types")
local types = require("types")

local M = {}

local function rows_of(rows: { persist_types.Row }?, err: error?, what: string): ({ persist_types.Row }?, error?)
    if err then return nil, failure.coded(errors.wrap(err, what .. " failed"), "internal") end
    return rows or {}, nil
end

-- published returns the current release identity and hash for each channel.
function M.published(ex: persist_types.Executor, catalog_id: string, product_id: string): ({ [string]: { release_id: string, hash: string } }?, error?)
    local rows, err = ex:query([[SELECT p.channel, p.release_id, r.hash
        FROM kickside_pim_publication p JOIN kickside_pim_release r
        ON r.catalog_id = p.catalog_id AND r.release_id = p.release_id
        WHERE p.catalog_id = $1 AND p.product_id = $2 AND p.state = 'published']], { catalog_id, product_id })
    if err then return nil, failure.coded(errors.wrap(err, "current publication read failed"), "internal") end
    local out: { [string]: { release_id: string, hash: string } } = {}
    for _, row in ipairs(rows or {}) do
        local decoded, derr = codec.decode_row(row, { channel = "text", release_id = "text", hash = "text" })
        if derr or not decoded then return nil, derr end
        out[decoded.channel :: string] = { release_id = decoded.release_id :: string, hash = decoded.hash :: string }
    end
    return out, nil
end

type Publication = { channel: string, release_id: string?, state: string, seq: integer }
M.Publication = Publication

-- publications lists a product's publication state per channel.
function M.publications(db: persist_types.Executor, catalog_id: string, product_id: string): ({ Publication }?, error?)
    local rows, err = db:query("SELECT channel, release_id, state, seq FROM kickside_pim_publication WHERE catalog_id = $1 AND product_id = $2 ORDER BY channel",
        { catalog_id, product_id })
    if err then return nil, failure.coded(errors.wrap(err, "publication read failed"), "internal") end
    local out: { Publication } = {}
    for _, r in ipairs(rows or {}) do
        local row, decode_err = codec.decode_row(r, { channel = "text", state = "text", seq = "int" })
        if decode_err or not row then return nil, decode_err end
        out[#out + 1] = { channel = row.channel :: string, release_id = narrow.text(row.release_id), state = row.state :: string, seq = row.seq :: integer }
    end
    return out, nil
end

-- channel_seen reports whether a channel still has publication rows.
function M.channel_seen(db: persist_types.Executor, catalog_id: string, channel: string): (boolean?, error?)
    local rows, err = db:query("SELECT 1 AS present FROM kickside_pim_publication WHERE catalog_id = $1 AND channel = $2 LIMIT 1", { catalog_id, channel })
    if err then return nil, failure.coded(errors.wrap(err, "channel lookup failed"), "internal") end
    return #(rows or {}) > 0, nil
end

function M.publication_state(db: persist_types.Executor, catalog_id: string, product_id: string, channel: string): (string?, error?)
    local rows, err = db:query("SELECT state FROM kickside_pim_publication WHERE catalog_id = $1 AND channel = $2 AND product_id = $3",
        { catalog_id, channel, product_id })
    if err then return nil, failure.coded(errors.wrap(err, "publication state read failed"), "internal") end
    local row = rows and rows[1]
    if not row then return nil, nil end
    return codec.need(row, "state")
end

function M.publication_floor(db: persist_types.Executor, catalog_id: string, channel: string, after: types.PublicationCursor): (persist_types.Row?, error?)
    local seen = after.expiry_floor or { seq = 0, product_id = "" }
    local rows, err = db:query([[WITH floor AS (
        SELECT seq, product_id FROM kickside_pim_publication_floor WHERE catalog_id = $1 AND channel = $2
    )
    SELECT seq, product_id,
        CASE WHEN (seq, product_id) > ($3, $4) AND (seq, product_id) > ($5, $6) THEN 1 ELSE 0 END AS expired
        FROM floor]],
        { catalog_id, channel, after.seq, after.product_id, seen.seq, seen.product_id })
    if err then return nil, failure.coded(errors.wrap(err, "publication floor read failed"), "internal") end
    if not rows or not rows[1] then return nil, nil end
    return codec.decode_row(rows[1], { seq = "int", product_id = "text", expired = "int" })
end

-- feed pages one channel in (seq, product_id) order with its releases.
function M.feed(db: persist_types.Executor, catalog_id: string, channel: string, after: types.FeedPosition, limit: integer): ({ persist_types.Row }?, error?)
    local rows, err = db:query([[SELECT p.product_id, p.release_id, p.state, p.seq, p.updated_at, r.snapshot, r.hash, r.version
        FROM kickside_pim_publication p LEFT JOIN kickside_pim_release r ON r.catalog_id = p.catalog_id AND r.release_id = p.release_id
        WHERE p.catalog_id = $1 AND p.channel = $2 AND (p.seq, p.product_id) > ($3, $4) ORDER BY p.seq, p.product_id LIMIT $5]],
        { catalog_id, channel, after.seq, after.product_id, limit })
    return rows_of(rows, err, "publications read")
end

local RELEASE_COLUMNS = "release_id, product_id, version, generation, snapshot, hash, channels, seq, created_at"

-- get reads one release row.
function M.get(db: persist_types.Executor, catalog_id: string, release_id: string): (persist_types.Row?, error?)
    local rows, err = db:query("SELECT " .. RELEASE_COLUMNS .. " FROM kickside_pim_release WHERE catalog_id = $1 AND release_id = $2", { catalog_id, release_id })
    if err then return nil, failure.coded(errors.wrap(err, "release read failed"), "internal") end
    return rows and rows[1] or nil, nil
end

-- history pages a product's releases newest first, before a seq.
function M.history(db: persist_types.Executor, catalog_id: string, product_id: string, before: integer?, limit: integer): ({ persist_types.Row }?, error?)
    local params: persist_types.SqlParams = { catalog_id, product_id }
    local statement = "SELECT " .. RELEASE_COLUMNS .. " FROM kickside_pim_release WHERE catalog_id = $1 AND product_id = $2"
    if before then
        params[#params + 1] = before
        statement = statement .. " AND seq < $" .. #params
    end
    params[#params + 1] = limit
    statement = statement .. " ORDER BY seq DESC LIMIT $" .. #params
    local rows, err = db:query(statement, params)
    return rows_of(rows, err, "releases read")
end

function M.insert(tx: persist_types.Executor, catalog_id: string, b: types.ReleaseBody, seq: integer): (boolean?, error?)
    local _, err = tx:execute([[INSERT INTO kickside_pim_release (catalog_id, release_id, product_id, version, generation, snapshot,
        hash, channels, seq, created_at) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10) ON CONFLICT (catalog_id, release_id) DO NOTHING]],
        { catalog_id, b.release_id, b.product_id, b.version, b.generation, values.canonical(b.snapshot), b.hash,
            values.canonical(b.channels), seq, clock.now() })
    if err then return nil, failure.coded(errors.wrap(err, "release write failed"), "internal") end
    return true, nil
end

-- publish records a channel's publication state for a product when seq is newer
-- than the one it holds. Downstream modules read these rows as a feed.
function M.publish(tx: persist_types.Executor, catalog_id: string, channel: string, product_id: string, release_id: string?,
    state: string, seq: integer): (boolean?, error?)
    local _, err = tx:execute([[INSERT INTO kickside_pim_publication (catalog_id, channel, product_id, release_id, state, seq, updated_at)
        VALUES ($1, $2, $3, $4, $5, $6, $7)
        ON CONFLICT (catalog_id, channel, product_id) DO UPDATE SET release_id = excluded.release_id, state = excluded.state,
        seq = excluded.seq, updated_at = excluded.updated_at WHERE kickside_pim_publication.seq < excluded.seq]],
        { catalog_id, channel, product_id, release_id or sql.NULL, state, seq, clock.now() })
    if err then return nil, failure.coded(errors.wrap(err, "publication write failed"), "internal") end
    return true, nil
end

-- unpublish_where withdraws the published rows matching column = value,
-- optionally only on the listed channels.
function M.unpublish_where(tx: persist_types.Executor, catalog_id: string, column: "product_id" | "channel", value: string,
    channels: { [string]: boolean }?, seq: integer): (boolean?, error?)
    local rows, err = tx:query("SELECT channel, product_id, release_id FROM kickside_pim_publication WHERE catalog_id = $1 AND "
        .. column .. " = $2 AND state = 'published'", { catalog_id, value })
    if err then return nil, failure.coded(errors.wrap(err, "published rows read failed"), "internal") end
    for _, r in ipairs(rows or {}) do
        if not channels or channels[r.channel] then
            local decoded, derr = codec.decode_row(r, { channel = "text", product_id = "text" })
            if derr or not decoded then return nil, derr end
            local _, perr = M.publish(tx, catalog_id, decoded.channel :: string, decoded.product_id :: string, narrow.text(r.release_id), "withdrawn", seq)
            if perr then return nil, perr end
        end
    end
    return true, nil
end

type Withdrawn = { rows: integer, more: boolean }

function M.withdraw_channel(tx: persist_types.Executor, catalog_id: string, channel: string, seq: integer, at: string?,
    limit: integer): (Withdrawn?, error?)
    local rows, err = tx:query([[SELECT product_id FROM kickside_pim_publication WHERE catalog_id = $1 AND channel = $2
        AND state = 'published' ORDER BY product_id LIMIT $3]], { catalog_id, channel, math.max(limit, 1) })
    if err then return nil, failure.coded(err, "internal") end
    local count = #(rows or {})
    if limit == 0 then return { rows = 0, more = count > 0 }, nil end
    for _, row in ipairs(rows or {}) do
        local _, write_err = tx:execute([[UPDATE kickside_pim_publication SET state = 'withdrawn', seq = $1, updated_at = $2
            WHERE catalog_id = $3 AND channel = $4 AND product_id = $5]], { seq, at, catalog_id, channel, row.product_id })
        if write_err then return nil, failure.coded(write_err, "internal") end
    end
    return { rows = count, more = count == limit }, nil
end

-- The owner holds the catalog lock. A reader's snapshot sees both the
-- withdrawals and their expiry floor before or after this transaction.
function M.prune_publications(tx: persist_types.Executor, catalog_id: string, before: string, limit: integer): (integer?, error?)
    local rows, err = tx:query([[SELECT channel, product_id, seq FROM kickside_pim_publication
        WHERE catalog_id = $1 AND state <> 'published' AND updated_at < $2
        ORDER BY updated_at, channel, product_id LIMIT $3]], { catalog_id, before, limit })
    if err then return nil, failure.coded(errors.wrap(err, "publication expiry read failed"), "internal") end
    for _, row in ipairs(rows or {}) do
        local _, derr = tx:execute([[DELETE FROM kickside_pim_publication
            WHERE catalog_id = $1 AND channel = $2 AND product_id = $3]], { catalog_id, row.channel, row.product_id })
        if derr then return nil, failure.coded(errors.wrap(derr, "publication expiry delete failed"), "internal") end
        local _, ferr = tx:execute([[INSERT INTO kickside_pim_publication_floor (catalog_id, channel, seq, product_id)
            VALUES ($1, $2, $3, $4) ON CONFLICT (catalog_id, channel) DO UPDATE
            SET seq = excluded.seq, product_id = excluded.product_id
            WHERE (kickside_pim_publication_floor.seq, kickside_pim_publication_floor.product_id) < (excluded.seq, excluded.product_id)]],
            { catalog_id, row.channel, row.seq, row.product_id })
        if ferr then return nil, failure.coded(errors.wrap(ferr, "publication floor write failed"), "internal") end
    end
    return #(rows or {}), nil
end

return M
