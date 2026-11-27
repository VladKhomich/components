-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Filter SQL and bind order from dfc2653f, captured on both engines.
type Golden = { sql: string, args: string, residual: boolean?, incomplete: boolean? }

local sqlite: { [string]: Golden } = {
    id = {
        sql = [=[root.item_id IN (?, ?)]=],
        args = "[\"r1\",\"r2\"]",
    },
    eq = {
        sql = [=[root.f1 = ?]=],
        args = "[\"u1\"]",
    },
    neq = {
        sql = [=[(root.f1 IS NULL OR root.f1 <> ?)]=],
        args = "[\"slate\"]",
        residual = true,
    },
    ["in"] = {
        sql = [=[root.f1 IN (?, ?)]=],
        args = "[\"moss\",\"slate\"]",
    },
    nin = {
        sql = [=[(root.f2 IS NULL OR root.f2 NOT IN (?, ?))]=],
        args = "[1,2]",
        residual = true,
    },
    null = {
        sql = [=[root.f1 IS NULL]=],
        args = "[]",
    },
    present = {
        sql = [=[root.f1 IS NOT NULL]=],
        args = "[]",
    },
    lt = {
        sql = [=[root.f2 < ?]=],
        args = "[1]",
    },
    lte = {
        sql = [=[root.f2 <= ?]=],
        args = "[2]",
    },
    gt = {
        sql = [=[root.f2 > ?]=],
        args = "[3]",
    },
    gte = {
        sql = [=[root.f2 >= ?]=],
        args = "[4]",
    },
    between = {
        sql = [=[(root.f2 >= ? AND root.f2 <= ?)]=],
        args = "[1,2]",
    },
    prefix = {
        sql = [=[(root.f1 >= ? AND root.f1 < ?)]=],
        args = "[\"moss\",\"most\"]",
    },
    terminal_prefix = {
        sql = [=[root.f1 >= ?]=],
        args = "[\"􏿿\"]",
    },
    contains = {
        sql = [=[instr(root.f1, ?) > 0]=],
        args = "[\"m_os%\"]",
        residual = true,
    },
    state = {
        sql = [=[root.f1_state = ?]=],
        args = "[\"cleared\"]",
    },
    set_has = {
        sql = [=[root.item_id IN (SELECT s.item_id FROM gold_set s WHERE s.col = ? AND s.value_key IN (?))]=],
        args = "[\"f3\",\"moss\"]",
    },
    set_in = {
        sql = [=[root.item_id IN (SELECT s.item_id FROM gold_set s WHERE s.col = ? AND s.value_key IN (?, ?))]=],
        args = "[\"f3\",\"red\",\"blue\"]",
    },
    set_nin = {
        sql = [=[NOT EXISTS (SELECT 1 FROM gold_set s WHERE s.item_id = root.item_id AND s.col = ? AND s.value_key IN (?, ?))]=],
        args = "[\"f3\",\"red\",\"blue\"]",
        residual = true,
    },
    set_null = {
        sql = [=[NOT EXISTS (SELECT 1 FROM gold_set s WHERE s.item_id = root.item_id AND s.col = ?)]=],
        args = "[\"f3\"]",
        residual = true,
    },
    set_present = {
        sql = [=[EXISTS (SELECT 1 FROM gold_set s WHERE s.item_id = root.item_id AND s.col = ?)]=],
        args = "[\"f3\"]",
        residual = true,
    },
    member = {
        sql = [=[root.owner IN (?, ?)]=],
        args = "[\"a\",\"z\"]",
    },
    member_set = {
        sql = [=[root.item_id IN (SELECT s.item_id FROM gold_set s WHERE s.col = ? AND s.value_key IN (?, ?))]=],
        args = "[\"owners\",\"a\",\"z\"]",
    },
    member_empty = {
        sql = [=[1=0]=],
        args = "[]",
    },
    logic = {
        sql = [=[(root.f2 > ? AND (root.item_id IN (SELECT s.item_id FROM gold_set s WHERE s.col = ? AND s.value_key IN (?)) OR ((root.f1 = ?) IS NOT TRUE)))]=],
        args = "[1,\"f3\",\"red\",\"slate\"]",
        residual = true,
    },
    history_change = {
        sql = [=[(EXISTS (SELECT 1 FROM kickside_work_change h WHERE h.board_id = ? AND h.subject = (? || root.item_id) AND h.field_id = ? AND h.before = ? AND h.after = ? AND h.actor = ? AND h.at >= ? AND h.at <= ?))]=],
        args = "[\"gold-board\",\"i:\",1,\"\\\"moss\\\"\",\"\\\"slate\\\"\",\"u2\",\"2026-01-01T00:00:00.000000000Z\",\"2026-02-01T00:00:00.000000000Z\"]",
        residual = true,
    },
    history_held = {
        sql = [=[(EXISTS (SELECT 1 FROM kickside_work_change h WHERE h.board_id = ? AND h.subject = (? || root.item_id) AND h.field_id = ? AND h.after = ?) OR EXISTS (SELECT 1 FROM kickside_work_change h WHERE h.board_id = ? AND h.subject = (? || root.item_id) AND h.field_id = ? AND h.before = ?))]=],
        args = "[\"gold-board\",\"i:\",1,\"\\\"moss\\\"\",\"gold-board\",\"i:\",1,\"\\\"moss\\\"\"]",
        residual = true,
    },
    history_held_by = {
        sql = [=[(EXISTS (SELECT 1 FROM kickside_work_change h WHERE h.board_id = ? AND h.subject = (? || root.item_id) AND h.field_id = ? AND h.after = ? AND h.actor = ?))]=],
        args = "[\"gold-board\",\"i:\",1,\"\\\"moss\\\"\",\"u1\"]",
        residual = true,
    },
    history_overlap = {
        sql = [=[(EXISTS (SELECT 1 FROM kickside_work_change h WHERE h.board_id = ? AND h.subject = (? || root.item_id) AND h.field_id = ? AND h.after = ? AND h.at <= ? AND NOT EXISTS (SELECT 1 FROM kickside_work_change n WHERE n.board_id = ? AND n.subject = (? || root.item_id) AND n.field_id = ? AND (n.seq > h.seq OR (n.seq = h.seq AND n.n > h.n)) AND n.at < ?)) OR EXISTS (SELECT 1 FROM kickside_work_change h WHERE h.board_id = ? AND h.subject = (? || root.item_id) AND h.field_id = ? AND h.before = ? AND h.at >= ? AND NOT EXISTS (SELECT 1 FROM kickside_work_change n WHERE n.board_id = ? AND n.subject = (? || root.item_id) AND n.field_id = ? AND (n.seq < h.seq OR (n.seq = h.seq AND n.n < h.n)) AND n.at > ?)))]=],
        args = "[\"gold-board\",\"i:\",1,\"\\\"moss\\\"\",\"2026-02-01T00:00:00.000000000Z\",\"gold-board\",\"i:\",1,\"2026-01-01T00:00:00.000000000Z\",\"gold-board\",\"i:\",1,\"\\\"moss\\\"\",\"2026-01-01T00:00:00.000000000Z\",\"gold-board\",\"i:\",1,\"2026-02-01T00:00:00.000000000Z\"]",
        residual = true,
    },
    history_overlap_by = {
        sql = [=[(EXISTS (SELECT 1 FROM kickside_work_change h WHERE h.board_id = ? AND h.subject = (? || root.item_id) AND h.field_id = ? AND h.after = ? AND h.at <= ? AND h.actor = ? AND NOT EXISTS (SELECT 1 FROM kickside_work_change n WHERE n.board_id = ? AND n.subject = (? || root.item_id) AND n.field_id = ? AND (n.seq > h.seq OR (n.seq = h.seq AND n.n > h.n)) AND n.at < ?)))]=],
        args = "[\"gold-board\",\"i:\",1,\"\\\"moss\\\"\",\"2026-02-01T00:00:00.000000000Z\",\"u2\",\"gold-board\",\"i:\",1,\"2026-01-01T00:00:00.000000000Z\"]",
        residual = true,
    },
    interval_held = {
        sql = [=[EXISTS (SELECT 1 FROM kickside_work_interval v WHERE v.board_id = ? AND v.item_id = root.item_id AND v.field_id = ? AND v.value_key = ? AND v.started_at <= ? AND (v.ended_at IS NULL OR v.ended_at > ?) AND v.actor = ?)]=],
        args = "[\"gold-board\",\"state\",\"open\",\"2026-02-01T00:00:00.000000000Z\",\"2026-01-01T00:00:00.000000000Z\",\"u2\"]",
        residual = true,
    },
    interval_change = {
        sql = [=[EXISTS (SELECT 1 FROM (
                SELECT board_id,item_id,field_id,before_key AS before_value,value_key AS after_value,actor,started_at AS at
                FROM kickside_work_interval WHERE changed=1
                UNION ALL
                SELECT board_id,item_id,field_id,value_key AS before_value,end_value AS after_value,ended_by AS actor,ended_at AS at
                FROM kickside_work_interval WHERE end_seq IS NOT NULL
            ) v WHERE v.board_id=? AND v.item_id=root.item_id AND v.field_id=? AND v.after_value=? AND v.before_value=? AND v.actor=? AND v.at>=? AND v.at<=?)]=],
        args = "[\"gold-board\",\"state\",\"closed\",\"open\",\"u2\",\"2026-01-01T00:00:00.000000000Z\",\"2026-02-01T00:00:00.000000000Z\"]",
        residual = true,
    },
    children = {
        sql = [=[NOT EXISTS (SELECT 1 FROM gold_items t1 WHERE t1.parent_id = root.item_id AND t1.life = 'live' AND (t1.visible = ?) AND ((t1.f1 = ?) IS NOT TRUE))]=],
        args = "[\"member\",\"moss\"]",
        residual = true,
    },
    outward = {
        sql = [=[EXISTS (SELECT 1 FROM kickside_work_link l1 JOIN gold_items t1 ON t1.item_id = l1.to_id WHERE l1.board_id = ? AND l1.from_id = root.item_id AND l1.to_board_id = ? AND l1.type = ? AND t1.life = ? AND (t1.visible = ?))]=],
        args = "[\"gold-board\",\"gold-board\",\"depends\",\"live\",\"member\"]",
        residual = true,
    },
    inward = {
        sql = [=[(NOT EXISTS (SELECT 1 FROM kickside_work_link l1 JOIN gold_items t1 ON t1.item_id = l1.from_id WHERE l1.to_board_id = ? AND l1.to_id = root.item_id AND l1.board_id = ? AND l1.type = ? AND t1.life = ? AND (t1.visible = ?)) AND NOT EXISTS (SELECT 1 FROM kickside_work_link l1 WHERE l1.to_board_id = ? AND l1.to_id = root.item_id AND l1.board_id <> ? AND l1.type = ?))]=],
        args = "[\"gold-board\",\"gold-board\",\"depends\",\"live\",\"member\",\"gold-board\",\"gold-board\",\"depends\"]",
        residual = true,
    },
    symmetric = {
        sql = [=[(NOT EXISTS (SELECT 1 FROM kickside_work_link l1 JOIN gold_items t1 ON t1.item_id = CASE WHEN l1.from_id = root.item_id THEN l1.to_id ELSE l1.from_id END WHERE l1.board_id = ? AND l1.to_board_id = ? AND (l1.from_id = root.item_id OR l1.to_id = root.item_id) AND l1.type = ? AND t1.life = ? AND (t1.visible = ?) AND ((EXISTS (SELECT 1 FROM gold_items t2 WHERE t2.parent_id = t1.item_id AND t2.life = 'live' AND (t2.visible = ?))) IS NOT TRUE)) AND NOT EXISTS (SELECT 1 FROM kickside_work_link l1 WHERE ((l1.board_id = ? AND l1.from_id = root.item_id AND l1.to_board_id <> ?) OR (l1.to_board_id = ? AND l1.to_id = root.item_id AND l1.board_id <> ?)) AND l1.type = ?))]=],
        args = "[\"gold-board\",\"gold-board\",\"relates\",\"live\",\"member\",\"member\",\"gold-board\",\"gold-board\",\"gold-board\",\"gold-board\",\"relates\"]",
        residual = true,
    },
    awaiting = {
        sql = [=[EXISTS (SELECT 1 FROM gold_items t1 WHERE t1.parent_id = root.item_id AND t1.life = 'live' AND (t1.visible = ?) AND (t1.item_id = ?))]=],
        args = "[\"member\",\"actionable\"]",
        residual = true,
    },
    match = {
        sql = [=[(root.item_id IN (?,?) OR EXISTS (SELECT 1 FROM kickside_work_item s WHERE s.board_id = ? AND s.item_id = root.item_id AND (instr(s.item_id, ?) > 0)))]=],
        args = "[\"r1\",\"r2\",\"gold-board\",\"moss\"]",
        residual = true,
    },
    match_empty = {
        sql = [=[(1 = 0 OR EXISTS (SELECT 1 FROM kickside_work_item s WHERE s.board_id = ? AND s.item_id = root.item_id AND (instr(s.item_id, ?) > 0)))]=],
        args = "[\"gold-board\",\"empty\"]",
        residual = true,
    },
    match_incomplete = {
        sql = [=[((root.item_id IN (?) OR EXISTS (SELECT 1 FROM kickside_work_item s WHERE s.board_id = ? AND s.item_id = root.item_id AND (instr(s.item_id, ?) > 0))) OR EXISTS (SELECT 1 FROM gold_set s WHERE s.item_id = root.item_id AND s.col = ?))]=],
        args = "[\"r1\",\"gold-board\",\"partial\",\"f3\"]",
        residual = true,
        incomplete = true,
    },
    not_incomplete = {
        sql = [=[1=0]=],
        args = "[]",
        incomplete = true,
    },
    some_incomplete = {
        sql = [=[EXISTS (SELECT 1 FROM kickside_work_link l1 JOIN gold_items t1 ON t1.item_id = l1.to_id WHERE l1.board_id = ? AND l1.from_id = root.item_id AND l1.to_board_id = ? AND l1.type = ? AND t1.life = ? AND (t1.visible = ?) AND ((t1.item_id IN (?) OR EXISTS (SELECT 1 FROM kickside_work_item s WHERE s.board_id = ? AND s.item_id = t1.item_id AND (instr(s.item_id, ?) > 0)))))]=],
        args = "[\"gold-board\",\"gold-board\",\"depends\",\"live\",\"member\",\"r1\",\"gold-board\",\"partial\"]",
        residual = true,
        incomplete = true,
    },
    none_incomplete = {
        sql = [=[1=0]=],
        args = "[]",
        residual = true,
        incomplete = true,
    },
}

local postgres: { [string]: Golden } = {
    contains = {
        sql = [=[strpos(root.f1, ?) > 0]=],
        args = "[\"m_os%\"]",
        residual = true,
    },
    interval_held = {
        sql = [=[EXISTS (SELECT 1 FROM kickside_work_interval v WHERE v.board_id = ? AND v.item_id = root.item_id AND v.field_id = ? AND v.value_key = ? AND md5(v.value_key) = md5(CAST(? AS text)) AND v.started_at <= ? AND (v.ended_at IS NULL OR v.ended_at > ?) AND v.actor = ?)]=],
        args = "[\"gold-board\",\"state\",\"open\",\"open\",\"2026-02-01T00:00:00.000000000Z\",\"2026-01-01T00:00:00.000000000Z\",\"u2\"]",
        residual = true,
    },
    match = {
        sql = [=[(root.item_id IN (?,?) OR EXISTS (SELECT 1 FROM kickside_work_item s WHERE s.board_id = ? AND s.item_id = root.item_id AND (strpos(s.item_id, ?) > 0)))]=],
        args = "[\"r1\",\"r2\",\"gold-board\",\"moss\"]",
        residual = true,
    },
    match_empty = {
        sql = [=[(1 = 0 OR EXISTS (SELECT 1 FROM kickside_work_item s WHERE s.board_id = ? AND s.item_id = root.item_id AND (strpos(s.item_id, ?) > 0)))]=],
        args = "[\"gold-board\",\"empty\"]",
        residual = true,
    },
    match_incomplete = {
        sql = [=[((root.item_id IN (?) OR EXISTS (SELECT 1 FROM kickside_work_item s WHERE s.board_id = ? AND s.item_id = root.item_id AND (strpos(s.item_id, ?) > 0))) OR EXISTS (SELECT 1 FROM gold_set s WHERE s.item_id = root.item_id AND s.col = ?))]=],
        args = "[\"r1\",\"gold-board\",\"partial\",\"f3\"]",
        residual = true,
        incomplete = true,
    },
    some_incomplete = {
        sql = [=[EXISTS (SELECT 1 FROM kickside_work_link l1 JOIN gold_items t1 ON t1.item_id = l1.to_id WHERE l1.board_id = ? AND l1.from_id = root.item_id AND l1.to_board_id = ? AND l1.type = ? AND t1.life = ? AND (t1.visible = ?) AND ((t1.item_id IN (?) OR EXISTS (SELECT 1 FROM kickside_work_item s WHERE s.board_id = ? AND s.item_id = t1.item_id AND (strpos(s.item_id, ?) > 0)))))]=],
        args = "[\"gold-board\",\"gold-board\",\"depends\",\"live\",\"member\",\"r1\",\"gold-board\",\"partial\"]",
        residual = true,
        incomplete = true,
    },
}

return { sqlite = sqlite, postgres = postgres }
