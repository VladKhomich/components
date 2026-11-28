-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local domain = require("domain")
type Deadline = domain.Deadline
type JobLease = { token: string, execution_seq: integer }
type SlotJob = { id: string, lease_token: string, execution_seq: integer, scheduled_at: string?, deadline: string? }
type SlotInput = { job: SlotJob?, payload: { board_id: string?, trace_context: domain.TraceContext? }? }
type Slot = { kind: string, batch_id: string, owner: string, batches: string }
type SlotResult = { self_completed: boolean?, completion: unknown }
type BoardBatchResult = { done: boolean?, candidates: integer?, stranded: integer? }
type RecomputeRequest = { board_id: string, deadline: string?, trace_context: domain.TraceContext? }
type RecomputeResult = { done: boolean }
type RebalanceRequest = { board_id: string, deadline: string?, trace_context: domain.TraceContext? }
type RebalanceResult = { done: boolean }

type MigrationResult = { self_completed: boolean?, migrated: boolean?, completion: unknown }

type ProcessRequest = { board_id: string, item: string, state: string?, visit: integer?, timer: string?, attempt: integer?, scheduled_at: string?, deadline: string?, trace_context: domain.TraceContext? }
type ProcessResult = { rearm: string?, record: { status: string }?, settle: boolean?, self_completed: boolean?, completion: unknown }
type ProcessInput = { payload: ProcessRequest, job: SlotJob }
return { ProcessRequest = ProcessRequest, ProcessResult = ProcessResult, ProcessInput = ProcessInput, BoardBatchResult = BoardBatchResult, Deadline = Deadline, JobLease = JobLease, SlotJob = SlotJob, SlotInput = SlotInput, SlotResult = SlotResult, RecomputeRequest = RecomputeRequest,
    RecomputeResult = RecomputeResult, RebalanceRequest = RebalanceRequest, RebalanceResult = RebalanceResult,
    MigrationResult = MigrationResult, Slot = Slot }
