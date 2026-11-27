-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
type Generation = { id: string, schema: integer, scope: string, registration: integer }
type State = { revision: integer?, active: Generation?, building: Generation?, retired: string?, token: string?, deleting: boolean? }
type Candidate = { item_id: string, source_seq: integer }
type Document = Candidate & { item_key: string, content: string }
type Resolution = { ids: { string }, incomplete: boolean? }
type ResolverRequest = { board_id: string, query: string, limit: integer }
type Selection = { board_id: string, scope: string, generation: integer, as_of: integer, restricted: boolean }
type WorkerConfig = { board_id: string, attachment_id: string, plugin: string, start_seq: integer }
type ProjectionRequest = { thread_id: string, projection: { id: string, kind: string, body: { worker_config: WorkerConfig } },
    range: { from_seq: integer, to_seq: integer } }
type ProjectionResult = { last_seq: integer, patch: { token: string? }? }

return { Generation = Generation, State = State, Candidate = Candidate, Document = Document, Resolution = Resolution, ResolverRequest = ResolverRequest, Selection = Selection, ProjectionRequest = ProjectionRequest, ProjectionResult = ProjectionResult }
