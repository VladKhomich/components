// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { expect, it } from 'vitest'
import { completeItemPage } from '../issue/work'
import { WorkError } from '../work/client'
import { searchRequest, searchProblem } from './model'

it('uses Work lexical match and passes the saved view cursor unchanged', () => {
  expect(searchRequest('  ROPS-1  ', undefined, 'opaque')).toEqual({
    body: { where: { match: 'ROPS-1' }, limit: 20, after: 'opaque' },
  })
  expect(searchRequest('', 'view-1', 'opaque')).toEqual({ view: 'view-1', body: { limit: 20, after: 'opaque' } })
  expect(searchRequest('   ')).toBeUndefined()
})
it('keeps verified rows and the cursor when search is incomplete', () => {
  const page = { items: [], after: 'cursor', incomplete: true, as_of: 1, reindexing: false }
  expect(completeItemPage(page, true)).toEqual({ rows: [], after: 'cursor', incomplete: true })
  expect(() => completeItemPage(page)).toThrow(WorkError)
  expect(() => completeItemPage({ ...page, reindexing: true }, true)).toThrow(WorkError)
})
it('asks callers to retry while indexing', () => {
  expect(searchProblem(new WorkError({ code: 'search_indexing' }, 503)).message).toMatch(/indexing/i)
})
