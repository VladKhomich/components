-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local db = require("db")
local json = require("json")
local types = require("types")
local M = {}

function M.attach(ex: db.Executor, board: string, attachment: string): (boolean, error?)
    local _, err = ex:execute([[INSERT INTO kickside_work_templates_attachment (board_id, attachment_id)
        VALUES ($1,$2) ON CONFLICT (board_id) DO UPDATE SET attachment_id = excluded.attachment_id]], { board, attachment })
    return err == nil, err
end

function M.detach(ex: db.Executor, attachment: string): (boolean, error?)
    local _, err = ex:execute("DELETE FROM kickside_work_templates_attachment WHERE attachment_id = $1", { attachment })
    return err == nil, err
end

function M.attachment(ex: db.Executor, board: string): (string?, error?)
    local rows, err = ex:query("SELECT attachment_id FROM kickside_work_templates_attachment WHERE board_id = $1", { board })
    return rows and rows[1] and (rows[1].attachment_id :: string), err
end

local function decode(row: { [string]: unknown }): (types.Version?, error?)
    local record, err = json.decode(row.record :: string)
    if err then return nil, err end
    return { record = record :: types.Record, archived = row.archived :: integer }, nil
end

function M.version(ex: db.Executor, attachment: string, template: string, version: string): (types.Version?, error?)
    local rows, err = ex:query([[SELECT record, archived FROM kickside_work_templates_version
        WHERE attachment_id = $1 AND template_id = $2 AND version = $3 AND published > 0]], { attachment, template, version })
    if err or not rows or not rows[1] then return nil, err end
    return decode(rows[1])
end

function M.active(ex: db.Executor, attachment: string): ({ types.Record }?, error?)
    local rows, err = ex:query([[SELECT record, archived FROM kickside_work_templates_version
        WHERE attachment_id = $1 AND published > 0 AND archived = 0 ORDER BY template_id, version LIMIT 128]], { attachment })
    if err or not rows then return nil, err end
    local result: { types.Record } = {}
    for _, row in ipairs(rows) do
        local version, decode_err = decode(row)
        if decode_err or not version then return nil, decode_err end
        result[#result + 1] = version.record
    end
    return result, nil
end

function M.stage(tx: db.Transaction, attachment: string, record: types.Record, body: string): (boolean?, error?)
    local locked, err = tx:execute([[UPDATE kickside_work_templates_attachment SET attachment_id = attachment_id
        WHERE attachment_id = $1]], { attachment })
    if err or not locked then return nil, err end
    if locked.rows_affected == 0 then
        return nil, errors.new({ kind = errors.NOT_FOUND, message = "Work Templates is inactive on this board",
            details = { code = "plugin_inactive" } })
    end
    local saved, save_err = tx:execute([[INSERT INTO kickside_work_templates_version (attachment_id, template_id, version, record)
        SELECT $1,$2,$3,$4 WHERE NOT EXISTS (SELECT 1 FROM kickside_work_templates_version
            WHERE attachment_id = $1 ORDER BY template_id, version LIMIT 1 OFFSET 127)]],
        { attachment, record.template_id, record.version, body })
    return saved and saved.rows_affected == 1, save_err
end

function M.fold(ex: db.Executor, attachment: string, id: string, version: string, seq: integer, published: boolean): (boolean?, error?)
    local statement = published and [[UPDATE kickside_work_templates_version SET published = $1
        WHERE attachment_id = $2 AND template_id = $3 AND version = $4 AND published = 0]]
        or [[UPDATE kickside_work_templates_version SET archived = $1
        WHERE attachment_id = $2 AND template_id = $3 AND version = $4 AND published > 0 AND archived = 0]]
    local _, err = ex:execute(statement, { seq, attachment, id, version })
    return err == nil, err
end

function M.delete(ex: db.Executor, attachment: string): (boolean, error?)
    local _, err = ex:execute("DELETE FROM kickside_work_templates_version WHERE attachment_id = $1", { attachment })
    return err == nil, err
end

function M.archived_attachments(ex: db.Executor, after: string, limit: integer): ({ string }?, error?)
    local rows, err = ex:query([[SELECT DISTINCT attachment_id FROM kickside_work_templates_version
        WHERE attachment_id > $1 AND archived > 0 ORDER BY attachment_id LIMIT $2]], { after, limit })
    if err or not rows then return nil, err end
    local ids: { string } = {}
    for _, row in ipairs(rows) do ids[#ids + 1] = row.attachment_id end
    return ids, nil
end

function M.retire(ex: db.Executor, attachment: string, boundary: integer, limit: integer): (integer?, error?)
    local result, err = ex:execute([[DELETE FROM kickside_work_templates_version
        WHERE (attachment_id, template_id, version) IN (
            SELECT attachment_id, template_id, version FROM kickside_work_templates_version
            WHERE attachment_id = $1 AND archived > 0 AND archived <= $2
            ORDER BY archived, template_id, version LIMIT $3
        )]], { attachment, boundary, limit })
    return result and result.rows_affected, err
end

function M.position(ex: db.Executor): (string?, error?)
    local rows, err = ex:query("SELECT cursor FROM kickside_work_templates_retirement WHERE id = 1")
    if err or not rows then return nil, err end
    return rows[1] and (rows[1].cursor :: string) or "", nil
end

function M.advance(ex: db.Executor, cursor: string): (boolean, error?)
    local _, err = ex:execute([[INSERT INTO kickside_work_templates_retirement (id, cursor) VALUES (1,$1)
        ON CONFLICT (id) DO UPDATE SET cursor = excluded.cursor]], { cursor })
    return err == nil, err
end

return M
