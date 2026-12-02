-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local M = {}
type Map = { [string]: unknown }
type Directory = { resolve: (self: Directory, Map) -> (unknown, error?) }
M.Directory = Directory
return M
