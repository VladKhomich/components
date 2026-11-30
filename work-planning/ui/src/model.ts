// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { ApiError } from './work'
import type { Issue, Schema, SprintPreview, State, WriteResult } from './types'

const sprintPageLimit = 20
export const memberPageLimit = 10
const planningTypes = ['sprint', 'milestone']

export function title(issue: Issue) {
  const value = issue.values.planning_name ?? issue.values.title ?? issue.values.name
  return typeof value === 'string' && value ? value : issue.key
}

function stateOf(schema: Schema, issue: Issue, id: string): State | undefined {
  const process = schema.processes.find(entry => entry.id === schema.item_types.find(type => type.id === issue.type)?.process)
  return process?.states.find(state => state.id === id)
}

export function stateLabel(schema: Schema, issue: Issue) {
  const label = (id: string) => stateOf(schema, issue, id)?.name ?? id.replaceAll('_', ' ')
  return typeof issue.state === 'string' ? label(issue.state) : Object.values(issue.state).map(label).join(', ')
}

export function stateSeverity(schema: Schema, issue: Issue) {
  const state = typeof issue.state === 'string' ? stateOf(schema, issue, issue.state) : undefined
  if (state?.id === 'blocked') return 'danger'
  if (state?.category === 'completed' || state?.category === 'done' || state?.id === 'done') return 'success'
  if (state?.category === 'started') return 'info'
  return 'secondary'
}

export function hasPoints(schema: Schema) {
  return schema.fields.some(field => field.code === 'story_points' && ['int', 'dec'].includes(field.form ?? ''))
}

export function sprintQuery(state: 'active' | 'planned' | 'closed', after?: unknown) {
  return {
    where: { and: [{ field: 'type', op: 'eq', value: 'sprint' }, { field: 'state', op: 'eq', value: state }] },
    order: [{ field: 'planning_start', dir: state === 'closed' ? 'desc' : 'asc' }],
    limit: sprintPageLimit,
    ...(after === undefined ? {} : { after }),
  }
}

export function sprintMemberQuery(board: string, sprint?: string, after?: unknown) {
  const membership = sprint
    ? { field: 'planning_sprint', op: 'eq', value: { board, item: sprint } }
    : { field: 'planning_sprint', op: 'is_null', value: true }
  return {
    where: { and: [{ field: 'type', op: 'nin', value: planningTypes }, membership] },
    order: [{ field: 'rank', dir: 'asc' }],
    limit: memberPageLimit,
    ...(after === undefined ? {} : { after }),
  }
}

export function sprintTotalsQuery(points: boolean, groupAfter?: string) {
  return {
    where: { field: 'type', op: 'nin', value: planningTypes },
    group_by: 'planning_sprint', group_limit: 50, group_after: groupAfter, limit: 1,
    ...(points ? { measures: [{ id: 'points', op: 'sum', field: 'story_points' }] } : {}),
  }
}

export function closeRequest(preview: SprintPreview, key: string) {
  return { snapshot: preview.snapshot, token: preview.token, key }
}

export function memberCount(preview?: SprintPreview) {
  return Array.isArray(preview?.snapshot.members) ? preview.snapshot.members.length : 0
}

export function sprintDates(sprint: Issue) {
  const { planning_start: start, planning_end: end } = sprint.values
  return typeof start === 'string' && typeof end === 'string' ? date(start) + ' – ' + date(end) : undefined
}

function date(value: string) {
  const when = new Date(/^\d{4}-\d{2}-\d{2}$/.test(value) ? value + 'T00:00:00' : value)
  return Number.isNaN(when.valueOf()) ? value : when.toLocaleDateString(undefined, { month: 'short', day: 'numeric' })
}

export class RefusedWrite extends ApiError {
  constructor(code?: string) {
    super({ details: code ? { code } : undefined, retryable: false }, 'Sprint closure', 200)
  }
}

export function checkedWrite(result: WriteResult): WriteResult {
  const refused = result.outcomes.find(outcome => outcome.rolled_back || !['applied', 'unchanged'].includes(outcome.status))
  if (refused || !result.applied && !result.outcomes.length) {
    const failure = result.outcomes.find(outcome => outcome.findings?.length && !outcome.rolled_back) ?? refused
    throw new RefusedWrite(failure?.findings?.[0]?.code ?? failure?.status)
  }
  return result
}

export function errorStatus(error: unknown) {
  return error instanceof ApiError ? error.status : undefined
}

export function isAccessLoss(error: unknown) {
  return [401, 403, 404].includes(errorStatus(error) ?? 0)
}

function retryable(error: unknown) {
  if (!(error instanceof ApiError)) return true
  return error.retryable ?? (error.status === undefined || error.status >= 500)
}

const messages: Record<string, string> = {
  planning_snapshot_stale: 'The board changed. Review a fresh preview before closing the sprint.',
  planning_sprint_inactive: 'This sprint is no longer active.',
  planning_rollover_ineligible: 'Choose a different planned or active sprint, or move the issues to Backlog.',
  planning_write_required: 'You need permission to edit this board to close the sprint.',
  planning_close_denied: 'Work refused the sprint closure. Check sprint and membership permissions.',
  planning_rollover_limit: 'Move unfinished issues out of the sprint to reduce the total below 200, then preview again.',
  planning_visibility_limit: 'Reduce the sprint membership and try previewing again.',
  work_read_incomplete: 'Work is updating this board. Try again in a moment.',
  permission_denied: 'You do not have permission to make this change.',
  version_conflict: 'An issue changed while you were working. Review the latest version and try again.',
}

export function problem(error: unknown): { message: string; code?: string } {
  const raw = error instanceof ApiError ? error.details?.code : undefined
  const code = typeof raw === 'string' && /^[a-zA-Z0-9_]+$/.test(raw) ? raw : undefined
  if (code && Object.hasOwn(messages, code)) return { code, message: messages[code]! }
  const status = errorStatus(error)
  const message = status === 403 ? 'You do not have access to do that.'
    : status === 404 ? 'That board or issue is no longer available.'
    : error instanceof ApiError ? 'Work could not complete the request. Try again.'
    : 'Could not reach Work. Check your connection and try again.'
  return { code, message }
}

// Repeats an uncertain write with the same idempotency key until Work answers.
export class KeyedWrite<Body extends object, Result> {
  private pending?: Body & { key: string }

  constructor(
    private readonly send: (body: Body & { key: string }) => Promise<Result>,
    private readonly key: () => string = () => crypto.randomUUID(),
  ) {}

  get uncertain() {
    return this.pending !== undefined
  }

  async submit(body: Body): Promise<Result> {
    const request = this.pending ?? Object.freeze({ ...(JSON.parse(JSON.stringify(body)) as Body), key: this.key() })
    this.pending = request
    try {
      const result = await this.send(request)
      this.pending = undefined
      return result
    } catch (error) {
      if (!retryable(error)) this.pending = undefined
      throw error
    }
  }
}
