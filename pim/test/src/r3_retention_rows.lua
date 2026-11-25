-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Isolate the review's eleven-catalog installation from unrelated suite fixtures.
local rows=require("rows")
local M={}
M.global_deadline=rows.global_deadline
M.position=rows.position
M.advance=rows.advance
M.Cursor=rows.Cursor
M.archive_page=rows.archive_page
M.prune_class=rows.prune_class
M.deadline=rows.deadline
M.Tombstone=rows.Tombstone
M.tombstones=rows.tombstones
M.prune_tombstones=rows.prune_tombstones
function M.catalogs(db,_dialect,position,limit)
    return db:query([[SELECT catalog_id,compiled,retention_after,0 AS teardown FROM kickside_pim_catalog
        WHERE (catalog_id>$1 OR (catalog_id=$1 AND $2=1)) AND catalog_id LIKE 'r3-protected-%'
        ORDER BY catalog_id LIMIT $3]],{position.catalog_id,position.inclusive,limit})
end
return M
