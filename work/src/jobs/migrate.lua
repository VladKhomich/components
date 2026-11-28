-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local consts = require("consts")
local M = {}
M.kind = "migration"
M.batch_id = "kickside.work.jobs:migrate_batch"
M.owner = consts.MIGRATION_OWNER
M.batches = "migration_batches_per_run"
M.batch = require("migration").batch
return M
