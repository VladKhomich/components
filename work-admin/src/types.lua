-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local read = require("read")
local M = {}
type Map = { [string]: unknown }
type PluginOptions = read.PluginOptions
type FieldTypeOption = read.FieldTypeOption
type Board = { get_schema: (self: Board, Map) -> (unknown, error?),
    schema_options: (self: Board, Map) -> (PluginOptions?, error?) }
type Directory = { resolve: (self: Directory, Map) -> (unknown, error?) }
M.Map = Map
M.Board = Board
M.Directory = Directory
M.PluginOptions = PluginOptions
M.FieldTypeOption = FieldTypeOption
return M
