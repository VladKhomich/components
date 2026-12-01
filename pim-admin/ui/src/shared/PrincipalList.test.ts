// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import '../test/setup'
import { expect, it, vi } from 'vitest'
import { flushPromises, mount } from '@vue/test-utils'
import PrincipalList from './PrincipalList.vue'
import { principalLabels } from './labels'
vi.mock('./labels', async importOriginal => ({ ...await importOriginal<typeof import('./labels')>(), principalLabels: vi.fn() }))

it('shows why names cannot load and clears the message once they do', async () => {
  vi.mocked(principalLabels).mockRejectedValueOnce(new Error('People are unavailable.'))
  const w = mount(PrincipalList, { props: { modelValue: ['user-1'], catalogId: 'cat' } }); await flushPromises()
  expect(w.find('[role="alert"]').text()).toContain('People are unavailable.')
  vi.mocked(principalLabels).mockResolvedValueOnce({ 'user-1': 'Ada Lovelace' })
  await w.setProps({ modelValue: ['user-1', 'user-2'] }); await flushPromises()
  expect(w.find('[role="alert"]').exists()).toBe(false)
  expect(w.text()).toContain('Ada Lovelace')
})
