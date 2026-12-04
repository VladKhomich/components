-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local bulk = require("bulk")
local codec = require("codec")
local failure = require("failure")
local json = require("json")
local narrow = require("narrow")
local persist_types = require("persist_types")
local sql = require("sql")
local types = require("types")

local M = {}



local function term_row(row: persist_types.Row): (persist_types.Term?, error?)
    local decoded, decode_err = codec.decode_row(row, { vocabulary = "text", code = "text", retired = "int", labels = "json" })
    if decode_err or not decoded then return nil, decode_err end
    row = decoded
    return { vocabulary = row.vocabulary :: string, code = row.code :: string, parent = narrow.text(row.parent), retired = row.retired :: integer,
        labels = row.labels :: { [string]: string } }, nil
end

function M.get(db: persist_types.Executor, catalog_id: string, vocabulary: string, code: string): (persist_types.Term?, error?)
    local rows, err = M.read(db, catalog_id, { { vocabulary = vocabulary, code = code } })
    if err then return nil, err end
    return rows and rows[1], nil
end

-- read loads exact vocabulary/code pairs in bounded statements.
function M.read(db: persist_types.Executor, catalog_id: string, refs: { types.TermRef }): ({ persist_types.Term }?, error?)
    local out: { persist_types.Term } = {}
    for first = 1, #refs, 10000 do
        local params: persist_types.SqlParams = { catalog_id }
        local pairs: { string } = {}
        for i = first, math.min(first + 9999, #refs) do
            params[#params + 1] = refs[i].vocabulary
            params[#params + 1] = refs[i].code
            pairs[#pairs + 1] = "($" .. (#params - 1) .. ", $" .. #params .. ")"
        end
        local rows, err = db:query("SELECT * FROM kickside_pim_term WHERE catalog_id = $1 AND (vocabulary, code) IN ("
            .. table.concat(pairs, ", ") .. ")", params)
        if err then return nil, failure.coded(errors.wrap(err, "term read failed"), "internal") end
        for _, row in ipairs(rows or {}) do
            local term, derr = term_row(row)
            if derr or not term then return nil, derr end
            out[#out + 1] = term
        end
    end
    -- The database does not order IN results, and references may span batches.
    -- Sort once after decoding so every caller sees the same tuple order.
    table.sort(out, function(a: persist_types.Term, b: persist_types.Term): boolean
        if a.vocabulary ~= b.vocabulary then return a.vocabulary < b.vocabulary end
        return a.code < b.code
    end)
    return out, nil
end

-- page reads one vocabulary's terms by code after a cursor: live ones, or every
-- one when retired is set; parent narrows to the children of one term.
function M.page(db: persist_types.Executor, catalog_id: string, vocabulary: string, filter: { parent: string?, retired: boolean?, after: string? },
    limit: integer): ({ persist_types.Term }?, error?)
    local params: persist_types.SqlParams = { catalog_id, vocabulary }
    local statement = "SELECT * FROM kickside_pim_term WHERE catalog_id = $1 AND vocabulary = $2"
    if not filter.retired then statement = statement .. " AND retired = 0" end
    if filter.parent ~= nil then
        params[#params + 1] = filter.parent
        statement = statement .. " AND parent = $" .. #params
    end
    if filter.after ~= nil then
        params[#params + 1] = filter.after
        statement = statement .. " AND code > $" .. #params
    end
    params[#params + 1] = limit
    statement = statement .. " ORDER BY code LIMIT $" .. #params
    local rows, err = db:query(statement, params)
    if err then return nil, failure.coded(errors.wrap(err, "term list failed"), "internal") end
    local out: { persist_types.Term } = {}
    for _, row in ipairs(rows or {}) do
        local term, derr = term_row(row)
        if derr or not term then return nil, derr end
        out[#out + 1] = term
    end
    return out, nil
end

function M.count_children(db: persist_types.Executor, catalog_id: string, vocabulary: string, code: string,
    pending: { [string]: boolean }?): (integer?, error?)
    local params: persist_types.SqlParams = { catalog_id, vocabulary, code }
    local extra = bulk.exclude_pending(params, pending, "code")
    local rows, err = db:query([[SELECT COUNT(*) AS n FROM kickside_pim_term
        WHERE catalog_id = $1 AND vocabulary = $2 AND parent = $3 AND retired = 0]] .. extra, params)
    return codec.count(rows, err, "child term count failed")
end

-- An indexed sibling seek supports bounded depth-first export.
function M.sibling(ex: persist_types.Executor, catalog_id: string, vocabulary: string, parent: string?, after: string): (persist_types.Row?, error?)
    local params: persist_types.SqlParams = { catalog_id, vocabulary, after }
    local condition = "parent IS NULL"
    if parent then
        condition = "parent = $4"
        params[4] = parent
    end
    local rows, err = ex:query("SELECT vocabulary, code, parent, labels, retired FROM kickside_pim_term"
        .. " WHERE catalog_id = $1 AND vocabulary = $2 AND code > $3 AND " .. condition .. " ORDER BY code LIMIT 1", params)
    if err then return nil, failure.coded(errors.wrap(err, "term sibling read failed"), "internal") end
    return rows and rows[1] or nil, nil
end

function M.has_parented(ex: persist_types.Executor, catalog_id: string, vocabulary: string): (boolean?, error?)
    local rows, err = ex:query([[SELECT 1 FROM kickside_pim_term
        WHERE catalog_id = $1 AND vocabulary = $2 AND parent IS NOT NULL LIMIT 1]], { catalog_id, vocabulary })
    if err then return nil, failure.coded(errors.wrap(err, "vocabulary parent link check failed"), "internal") end
    return rows ~= nil and rows[1] ~= nil, nil
end

function M.replace(tx: persist_types.Executor, catalog_id: string, body: types.TermBody, seq: integer): (boolean?, error?)
    local _, err = tx:execute("DELETE FROM kickside_pim_term WHERE catalog_id = $1 AND vocabulary = $2 AND code = $3",
        { catalog_id, body.vocabulary, body.code })
    if err then return nil, failure.coded(errors.wrap(err, "term row delete failed"), "internal") end
    local _, insert_err = tx:execute([[INSERT INTO kickside_pim_term (catalog_id, vocabulary, code, parent, labels, retired, updated_seq, retired_at)
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8)]], { catalog_id, body.vocabulary, body.code, body.parent or sql.NULL,
        json.encode(body.labels or {}), body.retired and 1 or 0, seq, body.retired and body.at or sql.NULL })
    if insert_err then return nil, failure.coded(errors.wrap(insert_err, "term row write failed"), "internal") end
    return true, nil
end

return M
