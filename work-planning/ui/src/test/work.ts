// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { api } from '@wippy-fe/proxy'
import { vi } from 'vitest'
import type { Issue, Schema } from '../types'

export const schema: Schema = {
  fields: [{ code: 'title', form: 'text' }, { code: 'story_points', form: 'int' }, { code: 'planning_sprint' }],
  item_types: [{ id: 'issue', title: 'Issue', process: 'flow' }, { id: 'sprint', title: 'Sprint', process: 'planning_sprint' }],
  processes: [
    { id: 'flow', states: [{ id: 'open', name: 'Open', category: 'backlog' }, { id: 'done', name: 'Done', category: 'completed' }] },
    { id: 'planning_sprint', states: [{ id: 'planned', name: 'Planned' }, { id: 'active', name: 'Active' }, { id: 'closed', name: 'Closed' }] },
  ],
}

export function sprint(id: string, name: string, state: string): Issue {
  return { id, key: id.toUpperCase(), type: 'sprint', state, values: { planning_name: name, planning_start: '2026-11-02', planning_end: '2026-11-13' } }
}

export function issue(id: string, title: string, points?: number): Issue {
  return { id, key: id.toUpperCase(), type: 'issue', state: 'open', values: { title, ...(points === undefined ? {} : { story_points: points }) } }
}

type Body = Record<string, any>
export type Route = (url: string, body: Body) => unknown

// Answers Work's envelope for each POST; a thrown value becomes an HTTP failure.
export function serve(route: Route) {
  vi.mocked(api.post).mockReset()
  vi.mocked(api.post).mockImplementation(async (url: string, body?: unknown) => {
    const data = route(url, (body ?? {}) as Body)
    if (data instanceof Failure) throw { response: { status: data.status, data: { success: false, details: { code: data.code }, retryable: data.retryable } } }
    return { data: { success: true, data } }
  })
}

export class Failure {
  constructor(readonly status: number, readonly code: string, readonly retryable?: boolean) {}
}

export function periodState(body: Body): string | undefined {
  return body.where?.and?.find((row: Body) => row.field === 'state')?.value
}

export function membership(body: Body): Body | undefined {
  return body.where?.and?.find((row: Body) => row.field === 'planning_sprint')
}

export function posts(path: string) {
  const calls = vi.mocked(api.post).mock.calls as [string, unknown?][]
  return calls.filter(([url]) => url.endsWith(path)).map(([, body]) => body as Body)
}
