-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local persist_types = require("persist_types")
local types = require("types")

type Snapshot<T> = (persist_types.Executor, types.CatalogState, string) -> (T?, error?)
type View = {
    declaration: types.Declaration,
    configs: types.JsonObject,
    vocabularies: { string },
    term_page: (string, string?, string) -> (types.ExportedTerm?, error?),
    product_page: (integer, string) -> ({ types.ExportedProduct }?, error?),
}
type Token = { projection_id: string, start_seq: integer, cursor: types.ChangesCursor?, bootstrapping: boolean }
type Body = { worker_config: { start_seq: integer }, token: string? }
type ScopeView = types.ReadStamp & { compiled: types.Compiled }
type Context = {
    catalog_id: string,
    request: types.WaitProductRequest,
    deadline: types.Deadline,
    cursor: types.ChangesCursor,
    floor: integer,
    observed: integer,
    product_id: string?,
}
type Notice = { status: string, last_seq: integer? }
type Observation = types.ReadStamp & { product: types.WaitProductMatch? }

return {
    Snapshot = Snapshot,
    View = View,
    Token = Token,
    Body = Body,
    ScopeView = ScopeView,
    Context = Context,
    Notice = Notice,
    Observation = Observation,
}
