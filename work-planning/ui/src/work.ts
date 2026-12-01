// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { api } from '@wippy-fe/proxy'
import { ApiError, request } from '../../../admin-http'
import type { BoardSchema, ItemPage, SprintPreview, WriteResult } from './types'

export { ApiError } from '../../../admin-http'

const work = '/api/v1/work'

function post<T>(path: string, body: unknown, what: string): Promise<T> {
  return request<T>(() => api.post(path, body), what)
}

export function boardRead<T>(board: string, operation: string, body: unknown, what: string): Promise<T> {
  return post<T>(`${work}/boards/${encodeURIComponent(board)}/${operation}`, body, what)
}

export function readSchema(board: string) {
  return boardRead<BoardSchema>(board, 'get_schema', {}, 'Board schema')
}

export async function queryItems(board: string, body: Record<string, unknown>, what: string) {
  const page = await boardRead<ItemPage>(board, 'query', body, what)
  if (page.reindexing || page.incomplete) throw new ApiError({ details: { code: 'work_read_incomplete' }, retryable: true }, what, 503)
  return { rows: page.items ?? [], after: page.after }
}

export function previewClosure(board: string, sprint: string, destination?: string) {
  return post<SprintPreview>(`${work}/sprints/plan_close`, { board_id: board, sprint_id: sprint, rollover_id: destination }, 'Sprint closure preview')
}

export function commitClosure(body: { snapshot: SprintPreview['snapshot']; token: string; key: string }) {
  return post<WriteResult>(`${work}/sprints/close`, body, 'Sprint closure')
}
