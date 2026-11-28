-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local storage = require("storage")
local types = require("types")
local codec = require("codec")
local M = {}

function M.version(ex: storage.Executor, attachment: string, template: string, version: string): (types.Row?, error?)
    local rows, err = ex:query([[SELECT record, field_identities, type_identity, archived FROM kickside_work_template_version
        WHERE attachment_id = $1 AND template_id = $2 AND version = $3]], { attachment, template, version })
    return rows and rows[1], err
end

function M.active(ex: storage.Executor, attachment: string, limit: integer): ({ types.Row }?, error?)
    return ex:query([[SELECT record, field_identities, type_identity, archived FROM kickside_work_template_version
        WHERE attachment_id = $1 AND archived = 0 ORDER BY template_id, version LIMIT $2]], { attachment, limit })
end

function M.full(ex: storage.Executor, attachment: string, limit: integer): (boolean?, error?)
    local rows, err = ex:query([[SELECT 1 FROM kickside_work_template_version
        WHERE attachment_id = $1 ORDER BY template_id, version LIMIT 1 OFFSET $2]], { attachment, limit - 1 })
    if err then return nil, err end
    return rows ~= nil and rows[1] ~= nil, nil
end

function M.publish(tx: storage.Executor, attachment: string, template: string, version: string,
    record: string, identities: string, type_id: string): (boolean, error?)
    local _, err = tx:execute([[INSERT INTO kickside_work_template_version
        (attachment_id, template_id, version, record, field_identities, type_identity) VALUES ($1,$2,$3,$4,$5,$6)]],
        { attachment, template, version, record, identities, type_id })
    return err == nil, err
end

function M.archive(tx: storage.Executor, attachment: string, template: string, version: string,
    expected: integer, seq: integer): (boolean, error?)
    local result, err = tx:execute([[UPDATE kickside_work_template_version SET archived = $1
        WHERE attachment_id = $2 AND template_id = $3 AND version = $4 AND archived = $5]],
        { seq, attachment, template, version, expected })
    return result ~= nil and result.rows_affected == 1, err
end

function M.delete_attachment(ex: storage.Executor, attachment: string): (boolean, error?)
    local _, err = ex:execute("DELETE FROM kickside_work_template_version WHERE attachment_id = $1", { attachment })
    return err == nil, err
end

function M.archived_attachments(ex: storage.Executor, after: string, limit: integer): ({ string }?, error?)
    local rows, err = ex:query([[SELECT DISTINCT attachment_id FROM kickside_work_template_version
        WHERE attachment_id > $1 AND archived > 0 ORDER BY attachment_id LIMIT $2]], { after, limit })
    if err then return nil, err end
    local ids: { string } = {}
    for _, row in ipairs(rows or {}) do
        local id, decode_err = codec.need(row, "attachment_id")
        if decode_err or not id then return nil, decode_err end
        ids[#ids + 1] = id
    end
    return ids, nil
end

function M.retire(ex: storage.Executor, attachment: string, boundary: integer, limit: integer): (integer?, error?)
    local result, err = ex:execute([[DELETE FROM kickside_work_template_version
        WHERE (attachment_id, template_id, version) IN (
            SELECT attachment_id, template_id, version FROM kickside_work_template_version
            WHERE attachment_id = $1 AND archived > 0 AND archived <= $2
            ORDER BY archived, template_id, version LIMIT $3
        )]], { attachment, boundary, limit })
    return result and result.rows_affected, err
end

return M
