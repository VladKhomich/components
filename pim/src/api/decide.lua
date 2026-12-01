-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- POST /pim/catalogs/{id}/proposals/{proposal_id}/decision - accept or reject a proposal.
local access = require("access")
local types = require("types")

local function handler()
    access.command(function(catalog: types.Catalog) return catalog.decide end, { "proposal_id" })
end

return { handler = handler }
