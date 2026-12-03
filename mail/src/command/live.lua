-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local database = require("database")
local error_envelope = require("error_envelope")
local live = require("live")
local originals = require("originals")
local reader = require("library_reader")
local state = require("live_repo")
local notify = require("notify")
local thread_events = require("thread_events")
local types = require("types")

local M = {}

function M.reconcile(boot: boolean?, after_seq: integer?): (boolean?, error?)
    local published, marker_err = live.marker()
    if marker_err then return nil, marker_err end
    local current, read_err = database.with_db(state.get_existing)
    if read_err then return nil, read_err end
    if not current and not boot then return false, nil end
    local seq = current and current.template_seq or 0
    if published == seq or (after_seq and seq <= after_seq) then return false, nil end
    local queued, err = database.with_tx(function(tx: database.Transaction, dialect: string): (boolean?, error?)
        local mark, lock_err = state.lock_existing(tx, dialect)
        if lock_err then return nil, lock_err end
        if not mark and not boot then return false, nil end
        local seq = mark and mark.template_seq or 0
        if after_seq and seq <= after_seq then return false, nil end
        local marker, check_err = live.marker()
        if check_err then return nil, check_err end
        if marker == seq then return false, nil end
        return state.enqueue_sync(tx, dialect, thread_events.library_thread_id(), seq)
    end)
    if err then return nil, err end
    if queued then
        local wake_err = notify.nudge()
        if wake_err then
            return queued, error_envelope.wrap(wake_err, "Mail library synchronization was queued with a notification failure", {
                code = "mail_notification_failed", committed = true,
            })
        end
    end
    return queued, nil
end

local function snapshot(tx: database.Transaction, marker: integer?): (types.LiveSnapshot?, error?)
    local mark, err = state.get(tx)
    if err then return nil, err end
    -- Replayed jobs only need the singleton sequence when this overlay is current.
    if marker and marker >= mark.template_seq then return nil, nil end
    local rows, read_err = reader.live_rows(tx)
    if read_err then return nil, read_err end
    return {seq = mark.template_seq, projected_seq = mark.projected_seq, rows = rows :: {types.Resource}}, nil
end

function M.publish(min_seq: integer?): (boolean?, error?)
    local overlay, open_err = live.open()
    if open_err then return nil, open_err end
    if not overlay then
        return nil, errors.new({kind = errors.INTERNAL, message = "Mail live overlay is unavailable",
            details = {code = "mail_library_overlay_missing"}})
    end
    local marker, marker_err = live.marker(overlay)
    if marker_err then return nil, marker_err end
    local data, read_err = database.with_tx(function(tx: database.Transaction): (types.LiveSnapshot?, error?)
        return snapshot(tx, marker)
    end, database.isolation.SERIALIZABLE)
    if read_err then return nil, read_err end
    if not data or (min_seq and data.projected_seq < min_seq) then return false, nil end
    local declared, declaration_err = originals.list()
    if declaration_err then return nil, declaration_err end
    local listed, list_err = overlay:entries()
    if list_err then return nil, list_err end
    return live.publish(overlay, listed :: {types.JetEntry}, data.rows, declared :: types.OriginalMap, data.seq)
end

return M
