-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local domain = require("domain")
local storage = require("storage")

type OptionSelection = domain.ReadStamp & { states: { domain.PluginState }, activations: { domain.PluginDecl } }
type PluginSelection = domain.ReadStamp & { state: domain.PluginState }
type PluginFeedToken = { projection_id: string, start_seq: integer, bootstrapping: boolean, cursor: domain.ChangesCursor? }
type ProjectionRegistration = { projection: { id: string, body: string | domain.JsonObject }, cursor: { job_id: string?, last_seq: integer, status: string, last_error: unknown? } }
type ProjectionRequest = { board_id: string, kind: string, projection_key: string? }
type ProjectionPosition = { id: string, generation: integer, last_seq: integer, status: string }
type ScopeFence = (domain.ScopeProjection) -> error?
type ScopePosition = { projection: domain.ScopeProjection, cursor: ProjectionPosition }
type WaitMatch = { id: string, state: string, version: integer }
type WaitObservation = domain.ReadStamp & { cursor: domain.ChangesCursor, item: WaitMatch? }
type WaitResult = { status: string, cursor: domain.ChangesCursor, item: WaitMatch? }
type WaitContext = { board_id: string, item: string, state: string, budget: domain.ReadBudget,
    deadline: domain.Deadline, cursor: domain.ChangesCursor? }
type ProjectionBody = { token: string?, meta: { worker_ref: string }?, worker_config: {
    board_id: string, plugin: string, attachment_id: string, config: domain.JsonObject, start_seq: integer, input: string,
}? }
type ReferenceOrder = { after: domain.Cursor?, admission: string }
type BoardAdmission = { generation: integer, digest: string, caller: domain.AccessCaller? }
type CrossAdmission = { ids: { string }, boards: { [string]: BoardAdmission }, sort: domain.Sort, reference: boolean }
type QueryPage = domain.ReadStamp & { incomplete: boolean?, group_limited: boolean?, scanned: integer?, groups: { domain.QueryGroup }?, group_after: string?, items: { domain.ItemView }, cursors: { domain.Cursor }, following: domain.Cursor?, after: domain.Cursor?, reindexing: boolean }
type ReadAllowance = { rows: integer, remaining: integer, deadline: domain.Deadline }
type GroupPosition = { parent: storage.GroupKey?, child: storage.GroupKey? }
type GroupBucket = { key: storage.GroupKey?, count: integer, rows: { domain.Row }, totals: { [integer]: string }?, children: { GroupBucket }? }
type GroupPage = { buckets: { GroupBucket }?, after: string?, limited: boolean, scanned: integer }
type CrossCandidate = { board: string, index: integer, key: domain.Cursor, item: domain.ItemView }
type PrincipalResult = domain.AccessCaller | boolean
type ReadContext = { partial: boolean?, allowance: ReadAllowance?, admitted: { [string]: boolean }, holders: { [string]: boolean }, caller: domain.AccessCaller? }
type PageCheck = (domain.Board) -> error?
type Snapshot<T> = (storage.Executor, domain.Board, string) -> (T?, error?)
type SnapshotPreparation = (domain.Board) -> error?
type Redactor = (string, unknown) -> (unknown, error?)
type TransitionCandidate = { item: domain.Item, root: domain.Item, transition: domain.Transition, region: string? }
type TransitionGroup = { candidates: { TransitionCandidate }, items: { domain.Item }, where: unknown, require: { string },
    model: domain.Model, process: domain.Process }

type AdmittedScope = { scope: domain.Scope, where: { [string]: { [string]: unknown } } }

return {
    OptionSelection = OptionSelection, AdmittedScope = AdmittedScope, ScopeFence = ScopeFence, ScopePosition = ScopePosition,
    ProjectionRequest = ProjectionRequest, ProjectionPosition = ProjectionPosition,
    WaitMatch = WaitMatch, WaitObservation = WaitObservation, WaitResult = WaitResult, WaitContext = WaitContext,
    PluginSelection = PluginSelection, PluginFeedToken = PluginFeedToken,
    ProjectionRegistration = ProjectionRegistration, ProjectionBody = ProjectionBody, ReferenceOrder = ReferenceOrder,
    BoardAdmission = BoardAdmission, CrossAdmission = CrossAdmission, QueryPage = QueryPage,
    ReadAllowance = ReadAllowance, GroupPosition = GroupPosition, GroupBucket = GroupBucket, GroupPage = GroupPage,
    CrossCandidate = CrossCandidate, PrincipalResult = PrincipalResult, ReadContext = ReadContext,
    PageCheck = PageCheck, Snapshot = Snapshot, SnapshotPreparation = SnapshotPreparation, Redactor = Redactor,
    TransitionCandidate = TransitionCandidate, TransitionGroup = TransitionGroup,
}
