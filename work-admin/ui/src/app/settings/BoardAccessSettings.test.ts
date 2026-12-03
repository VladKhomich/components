// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { afterEach, expect, it, vi } from 'vitest'
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils'
import { api } from '@wippy-fe/proxy'
import BoardAccessSettings from './BoardAccessSettings.vue'

enableAutoUnmount(afterEach)

function mountAccess(access: object[]) {
  vi.mocked(api.get)
    .mockResolvedValueOnce({ data: { success: true, access } })
    .mockResolvedValueOnce({ data: { success: true, capabilities: [] } })
  return mount(BoardAccessSettings, {
    props: { boardId: 'board', draft: {}, active: true, busy: false },
    global: { stubs: { VisibilityEditor: true } },
  })
}

it('requests names and lists direct access for people and groups only', async () => {
  vi.mocked(api.post).mockResolvedValue({ data: { success: true, data: { principals: [
    { type: 'user', id: 'person', label: 'Robin Vale' },
    { type: 'group', id: 'team', label: 'Dispatch team' },
  ] } } })
  const panel = mountAccess([
    { subject_type: 'service', subject_id: 'kickside.work.execution', access_mask: 15 },
    { subject_type: 'user', subject_id: 'person', access_mask: 15, owner: true },
    { subject_type: 'group', subject_id: 'team', access_mask: 1 },
  ])
  await flushPromises()

  expect(api.post).toHaveBeenCalledExactlyOnceWith('/api/v1/work-admin/boards/board/principal_labels', {
    refs: [{ type: 'group', id: 'team' }, { type: 'user', id: 'person' }],
  })
  expect(panel.get('ul').findAll('strong').map(row => row.text())).toEqual(['Robin Vale', 'Dispatch team'])
  expect(panel.text()).toContain('1 person and 1 group with direct access')
})

it('shows a refused name lookup alongside labels already available from the grants', async () => {
  vi.mocked(api.post).mockRejectedValue({ response: { status: 400, data: {
    success: false, error: 'Name lookup refused', kind: 'INVALID', details: { code: 'invalid_principal_refs' },
  } } })
  const panel = mountAccess([
    { subject_type: 'user', subject_id: 'owner', full_name: 'Robin Vale', access_mask: 15, owner: true },
    { subject_type: 'user', subject_id: 'person', access_mask: 1 },
  ])
  await flushPromises()

  expect(panel.get('ul').text()).toContain('Robin Vale')
  expect(panel.get('[role="alert"]').text()).toContain('Name lookup refused')
})
