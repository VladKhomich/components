-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local consts = require("consts")
local types = require("types")
return {
    migration = { kind = "migration", batch_id = "kickside.work.jobs:migrate_batch", owner = consts.MIGRATION_OWNER, batches = "migration_batches_per_run" },
    rebalance = { kind = "rebalance", batch_id = "kickside.work.jobs:rebalance_batch", owner = consts.REBALANCE_OWNER, batches = "rebalance_batches_per_run" },
    recompute = { kind = "recompute", batch_id = "kickside.work.jobs:recompute_batch", owner = consts.RECOMPUTE_OWNER, batches = "rebuild_batches_per_run" },
    reindex = { kind = "reindex", batch_id = "kickside.work.jobs:reindex_batch", owner = consts.REINDEX_OWNER, batches = "rebuild_batches_per_run" },
    plugins = { kind = "plugins", batch_id = "kickside.work.extensions:plugin_batch", owner = "kickside.work.jobs:plugins", batches = "plugin_batches_per_run" },
} :: { [string]: types.Slot }
