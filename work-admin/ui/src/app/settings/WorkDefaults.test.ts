// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { expect, it, vi } from 'vitest'
import { flushPromises, mount } from '@vue/test-utils'
import { host, loadByTagName } from '@wippy-fe/proxy'
import WorkDefaults from './WorkDefaults.vue'
import { getButton } from '../../test/controls'
import { visibility } from '../../test/setup'
// The tag cache is module state, so the failed load runs before any successful one.
it('loads the settings provider again when the host shows the page after a failed load', async () => {
  vi.mocked(loadByTagName).mockRejectedValueOnce(new Error('offline'))
  const w = mount(WorkDefaults); await flushPromises()
  expect(w.text()).toContain('Application settings are unavailable.')
  for (const task of visibility) await task()
  await flushPromises()
  expect(w.find('kickside-settings-provider').exists()).toBe(true); w.unmount()
})

it('keeps defaults in the existing shared settings provider and links back to board settings', async () => {
  const w = mount(WorkDefaults); await flushPromises()
  expect(JSON.parse(w.get('kickside-settings-provider').attributes('config')!)).toMatchObject({ namespace: 'kickside.work' })
  await getButton(w, 'Board settings').trigger('click')
  expect(host.navigate).toHaveBeenCalledWith('/system/work'); w.unmount()
})
