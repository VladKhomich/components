// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { ApiError } from './work'
import type { Issue, SavedSearch, Schema, State, ViewPage } from './types'

export const pageLimit = 20

export function title(issue: Issue) {
  const value = issue.values.title ?? issue.values.name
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

// Saved views that run as a flat issue list; grouped views answer with groups instead.
export function savedSearches(page: ViewPage): SavedSearch[] {
  const views = Array.isArray(page.views) ? page.views : []
  return views.filter(row => row.view && !row.view.group_by)
}

export function searchRequest(text: string, view?: SavedSearch, after?: unknown) {
  const term = text.trim()
  const page = { limit: pageLimit, ...(after === undefined ? {} : { after }) }
  if (view) return { view: view.view_id, crossBoard: view.view?.boards !== undefined, body: page }
  if (term) return { body: { ...page, where: { match: term } } }
}

export function isAccessLoss(error: unknown) {
  return error instanceof ApiError && [401, 403, 404].includes(error.status ?? 0)
}

const messages: Record<string, string> = {
  search_indexing: 'Search is indexing this board. Try again when the index is ready.',
  search_unavailable: 'Search is unavailable on this board.',
  search_candidates_limit: 'Refine your search to narrow the number of matching issues.',
  stale_view: 'This saved view changed. Select it again to refresh the results.',
  work_read_incomplete: 'Work is updating this board. Try again in a moment.',
  permission_denied: 'You do not have permission to make this change.',
}

export function problem(error: unknown): { message: string; code?: string } {
  const raw = error instanceof ApiError ? error.details?.code : undefined
  const code = typeof raw === 'string' && /^[a-zA-Z0-9_]+$/.test(raw) ? raw : undefined
  if (code && Object.hasOwn(messages, code)) return { code, message: messages[code]! }
  const status = error instanceof ApiError ? error.status : undefined
  const message = status === 403 ? 'You do not have access to do that.'
    : status === 404 ? 'That board or issue is no longer available.'
    : error instanceof ApiError ? 'Work could not complete the request. Try again.'
    : 'Could not reach Work. Check your connection and try again.'
  return { code, message }
}
