// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { api } from '@wippy-fe/proxy'
import { vi } from 'vitest'
import type { Issue, Schema } from '../types'

export const schema: Schema = {
  fields: [{ code: 'title' }, { code: 'priority', options: [{ id: 'high', label: 'High' }] }, { code: 'assignee' }],
  item_types: [{ id: 'task', title: 'Task', process: 'flow' }],
  processes: [{ id: 'flow', states: [{ id: 'open', name: 'Open', category: 'backlog' }, { id: 'done', name: 'Done', category: 'completed' }] }],
}

export function issue(id: string, title: string, values: Record<string, unknown> = {}): Issue {
  return { id, key: id.toUpperCase(), type: 'task', state: 'open', values: { title, ...values } }
}

type Body = Record<string, any>
export type Route = (url: string, body: Body) => unknown

// Answers Work's envelope for each POST; a Failure becomes an HTTP failure.
export function serve(route: Route) {
  vi.mocked(api.post).mockReset()
  vi.mocked(api.post).mockImplementation(async (url: string, body?: unknown) => {
    const data = route(url, (body ?? {}) as Body)
    if (data instanceof Failure) throw { response: { status: data.status, data: { success: false, details: { code: data.code } } } }
    if (url === '/api/v1/principals/resolve') return { data: { success: true, principals: data } }
    return { data: { success: true, data } }
  })
}

export class Failure {
  constructor(readonly status: number, readonly code: string) {}
}

export function posts(path: string) {
  const calls = vi.mocked(api.post).mock.calls as [string, unknown?][]
  return calls.filter(([url]) => url.endsWith(path)).map(([, body]) => body as Body)
}
