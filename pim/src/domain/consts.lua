-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Stable PIM identifiers, event types and limits.

local M = {}

M.PROJECTION_KIND = "kickside.pim:catalog_model"
M.CATALOG_IMPL = "kickside.pim.binding:catalog"
M.THREAD_CLASS = "pim.catalog"
M.REBUILD_OWNER = "kickside.pim.jobs:rebuild"
M.REBUILD_BATCH = "kickside.pim.jobs:rebuild_batch"
-- MERGE_OWNER is the term merge job; MERGE_BATCH the command it issues as the merging actor.
M.MERGE_OWNER = "kickside.pim.jobs:term_merge"
M.MERGE_BATCH = "kickside.pim.jobs:term_merge_batch"
M.RELEASE_OWNER = "kickside.pim.jobs:release_model"
M.RELEASE_BATCH = "kickside.pim.jobs:release_model_batch"
M.EXTERNAL_SOURCE = "pim"

local NS = "kickside.pim.events:"
M.EVENTS = {
    PLUGIN_REBUILD = NS .. "plugin.rebuild",
    PLUGIN_CONFIGURED = NS .. "plugin.configured",
    SCHEMA_APPLIED = NS .. "schema.applied",
    REBUILD_COMPLETED = NS .. "rebuild.completed",
    PRODUCT_CREATED = NS .. "product.created",
    PRODUCT_CHANGED = NS .. "product.changed",
    PRODUCT_CHECKED = NS .. "product.checked",
    PRODUCT_MOVED = NS .. "product.moved",
    PRODUCT_DELETED = NS .. "product.deleted",
    PRODUCT_RESTORED = NS .. "product.restored",
    ASSET_RESERVED = NS .. "asset.reserved",
    ASSETS_REAPING = NS .. "assets.reaping",
    PRODUCT_PURGED = NS .. "product.purged",
    TERM_CHANGED = NS .. "term.changed",
    MODEL_RELEASE_REQUESTED = NS .. "model.release_requested",
    PROPOSAL_SUBMITTED = NS .. "proposal.submitted",
    PROPOSAL_DECIDED = NS .. "proposal.decided",
    PRODUCT_RELEASED = NS .. "product.released",
    PRODUCT_WITHDRAWN = NS .. "product.withdrawn",
}

M.STATUSES = { active = true, draft = true, archived = true }

return M
