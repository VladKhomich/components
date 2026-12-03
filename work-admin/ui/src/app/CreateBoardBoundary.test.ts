// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { expect, it, vi } from 'vitest'
import { flushPromises, mount } from '@vue/test-utils'
import { api } from '@wippy-fe/proxy'
import CreateBoard from './CreateBoard.vue'
import { schemaForm } from '../test/controls'
it('sends the wizard create body through the declared HTTP boundary then updates metadata', async () => {
  vi.mocked(api.get).mockResolvedValue({ data: { success: true, data: { packs: [] } } })
  vi.mocked(api.post).mockImplementation(async (path: string, body: unknown) => {
    if (path === '/api/v1/work/boards') {
      expect(Object.keys(body as object).sort()).toEqual(['declaration', 'idempotency_key', 'title'])
      return { data: { success: true, data: { board_id: 'created' } } }
    }
    expect(path).toBe('/api/v1/work/boards/created/update')
    expect(body).toEqual({ description: 'Team work' })
    return { data: { success: true, data: { board_id: 'created', status: 'updated' } } }
  })
  const w = mount(CreateBoard, { props: { visible: true } }); await flushPromises()
  await w.get('#board-title').setValue('Delivery'); await w.get('#board-description').setValue('Team work')
  await w.get('form').trigger('submit'); await w.get('form').trigger('submit'); await flushPromises()
  expect(w.emitted('created')).toEqual([['created']]); w.unmount()
})

it('sends exact plugin configuration and opens the board after pack installation', async () => {
  let statusReads = 0
  const { default: SelectButton } = await import('primevue/selectbutton')
  vi.mocked(api.get).mockResolvedValue({ data: { success: true, data: { packs: [{ id: 'app:pack', title: 'Delivery', version: '1.0.0', icon: '', description: '', requires: ['app:plugin'], plugins: [{ plugin: 'app:plugin', installed: true, title: 'Delivery setup', config_schema: { type: 'object', properties: { folder: { type: 'string', title: 'Folder' } } } }] }] } } })
  vi.mocked(api.post).mockImplementation(async (path: string, body: unknown) => {
    if (path === '/api/v1/work/boards/configured/move_status') {
      expect(body).toEqual({ operation_id: 'installation' })
      return { data: { success: true, data: { status: ++statusReads === 1 ? 'pending' : 'done' } } }
    }
    expect(path).toBe('/api/v1/work/boards')
    expect(body).toEqual({ title: 'Configured board', declaration: { key_prefix: 'WORK' }, idempotency_key: expect.any(String), pack: 'app:pack', version: '1.0.0', starter: false, plugin_configs: { 'app:plugin': { folder: 'Documents' } } })
    return { data: { success: true, data: { board_id: 'configured', operation_id: 'installation' } } }
  })
  const w = mount(CreateBoard, { props: { visible: true } }); await flushPromises()
  await w.get('#board-title').setValue('Configured board'); await w.get('form').trigger('submit')
  await w.getComponent(SelectButton).setValue('app:pack')
  await flushPromises()
  const form = schemaForm(w)
  await form.change({ folder: 'Documents' }); await form.report()
  await w.get('form').trigger('submit'); await flushPromises()
  expect(w.emitted('created')).toBeUndefined()
  await vi.waitFor(() => expect(w.emitted('created')).toEqual([['configured']]))
  expect(statusReads).toBe(2)
  w.unmount()
})
