-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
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

return M
