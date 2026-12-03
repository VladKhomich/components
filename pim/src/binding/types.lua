-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")

type Request = { catalog_id: string, ids: { string } }
type Input = { thread_id: string?, range: types.ProjectionRange?, events: { types.RawEvent }? }
type Published = { published: boolean }
type Counts = { catalog: types.CatalogState, pending: integer? }
type Cached = { version: integer, schema: types.JsonObject }
type Result = { success: boolean, error: error? }
type Context = { catalog_id: unknown }
type Contribution = { tools: { { id: string } } }

return {
    Request = Request,
    Input = Input,
    Published = Published,
    Counts = Counts,
    Cached = Cached,
    Result = Result,
    Context = Context,
    Contribution = Contribution,
}
