// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { api } from '@wippy-fe/proxy'
import { ApiError, request } from '../../../admin-http'
import type { BoardSchema, ItemPage, ViewPage } from './types'

export { ApiError } from '../../../admin-http'

const work = '/api/v1/work'

function post<T>(path: string, body: unknown, what: string): Promise<T> {
  return request<T>(() => api.post(path, body), what)
}

function boardRead<T>(board: string, operation: string, body: unknown, what: string): Promise<T> {
  return post<T>(`${work}/boards/${encodeURIComponent(board)}/${operation}`, body, what)
}

export function readSchema(board: string) {
  return boardRead<BoardSchema>(board, 'get_schema', {}, 'Board schema')
}

export function listViews(board: string, after?: string) {
  return boardRead<ViewPage>(board, 'list_views', { limit: 20, after }, 'Saved searches')
}

// Search keeps verified rows of an incomplete page; a reindexing board has none to offer.
function searchPage(page: ItemPage, what: string) {
  if (page.reindexing) throw new ApiError({ details: { code: 'work_read_incomplete' }, retryable: true }, what, 503)
  return { rows: page.items ?? [], after: page.after, incomplete: page.incomplete === true }
}

export async function queryItems(board: string, body: Record<string, unknown>) {
  return searchPage(await boardRead<ItemPage>(board, 'query', body, 'Search'), 'Search')
}

export async function runView(view: string, body: Record<string, unknown>) {
  return searchPage(await post<ItemPage>(`${work}/views/${encodeURIComponent(view)}/run`, body, 'Saved search'), 'Saved search')
}

export async function resolvePrincipals(refs: { type: string; id: string }[]) {
  const { data } = await api.post('/api/v1/principals/resolve', { refs })
  return data?.success && Array.isArray(data.principals) ? data.principals as { type: string; id: string; label?: string }[] : []
}
