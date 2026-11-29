-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
type Generation = { id: string, schema: integer, scope: string, registration: integer }
type State = { revision: integer?, active: Generation?, building: Generation?, retired: string?, token: string?, deleting: boolean? }
type Candidate = { item_id: string, source_seq: integer }
type Document = Candidate & { item_key: string, content: string }
type WorkerConfig = { board_id: string, attachment_id: string, plugin: string, start_seq: integer }
type ProjectionRequest = { thread_id: string, projection: { id: string, kind: string, body: { worker_config: WorkerConfig } },
    range: { from_seq: integer, to_seq: integer } }
type ProjectionResult = { last_seq: integer, patch: { token: string? }? }

return { Generation = Generation, State = State, Candidate = Candidate, Document = Document, ProjectionRequest = ProjectionRequest, ProjectionResult = ProjectionResult }
