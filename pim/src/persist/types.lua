-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local index_row = require("index_row")
local types = require("types")

-- A database handle or an open transaction; statements run on either.
type Transaction = sql.Transaction
type Database = sql.DB
type Executor = Database | Transaction

-- SQL parameter lists and result rows; rows are narrowed field by field.
type SqlParams = { unknown }
type Row = { [string]: unknown }

type ItemRow = index_row.ItemRow
type Names = { base: string, item: string, set: string, fts: string }
-- System columns every generated item row keeps (kind text or int).
type SystemColumn = { name: string, kind: string }
-- Table is one catalog's generated table set at a layout.
type Table = { names: Names, layout: types.Layout }

-- TermRefRow locates one term reference inside a product's document.
type TermRefRow = { product_id: string, attribute_id: integer, ctx: string, path: string }
-- Condition is a clause over alias i (generated row) and r (product row).
type Condition = { sql: string, args: { unknown } }

return {
    Database = Database,
    Executor = Executor,
    Transaction = Transaction,
    SqlParams = SqlParams,
    Row = Row,
    ItemRow = ItemRow,
    Names = Names,
    SystemColumn = SystemColumn,
    Table = Table,
    TermRefRow = TermRefRow,
    Condition = Condition,
}
