// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { api } from '@wippy-fe/proxy'
import { expect, it, vi } from 'vitest'
import { work } from './api'
import { emptyOptions } from './types'

it('reads installed choices from the board options endpoint', async () => {
  const choice = { id: 'app:check', plugin: 'app:plugin', title: 'Release check' }
  const data = {
    ...emptyOptions(),
    schema_options: {
      plugins: [],
      field_types: [],
      guards: [choice],
      scopes: [{ ...choice, id: 'app:filter' }],
      ui_apps: [{ id: 'app:tracker', title: 'Tracker' }],
    },
  }
  vi.mocked(api.get).mockResolvedValueOnce({ data: { success: true, data } })
  expect(await work.options('board/id')).toEqual(data)
  expect(api.get).toHaveBeenLastCalledWith('/api/v1/work-admin/boards/board%2Fid/options', { params: undefined })
})

it('normalizes empty Wippy lists inside the options catalog', async () => {
  const data = { ...emptyOptions(), schema_options: { plugins: [], field_types: [], guards: {}, scopes: {}, ui_apps: {} } }
  vi.mocked(api.get).mockResolvedValueOnce({ data: { success: true, data } })
  expect(await work.options('board')).toEqual(emptyOptions())
})
