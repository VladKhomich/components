// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { expect, it } from 'vitest'
import { problem, savedSearches, searchRequest } from './model'
import { ApiError } from './work'

it('uses Work lexical match and passes the saved view cursor unchanged', () => {
  expect(searchRequest('  ROPS-1  ', undefined, 'opaque')).toEqual({
    body: { where: { match: 'ROPS-1' }, limit: 20, after: 'opaque' },
  })
  expect(searchRequest('', { view_id: 'view-1', view: { type: 'list' } }, 'opaque'))
    .toEqual({ view: 'view-1', crossBoard: false, body: { limit: 20, after: 'opaque' } })
  expect(searchRequest('   ')).toBeUndefined()
})

it('offers saved views that run as a flat issue list', () => {
  const page = { views: [
    { view_id: 'list', title: 'Mine', view: { type: 'list' } },
    { view_id: 'board', title: 'Board', view: { type: 'board', group_by: 'state' } },
    { view_id: 'gone', status: 'unavailable' },
  ] }
  expect(savedSearches(page).map(row => row.view_id)).toEqual(['list'])
  expect(savedSearches({ views: {} })).toEqual([])
})

it('asks people to retry while indexing', () => {
  expect(problem(new ApiError({ details: { code: 'search_indexing' } }, 'Search', 503)).message).toMatch(/indexing/i)
  expect(problem(new ApiError({ details: { code: 'search_candidates_limit' } }, 'Search', 400)).message).toMatch(/Refine/)
})
