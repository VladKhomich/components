-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local read = require("read")
local M = {}
type Map = { [string]: unknown }
type PluginOptions = read.PluginOptions
type FieldTypeOption = read.FieldTypeOption
type Directory = { resolve: (self: Directory, Map) -> (unknown, error?) }
M.Map = Map
M.Directory = Directory
M.PluginOptions = PluginOptions
M.FieldTypeOption = FieldTypeOption
return M
