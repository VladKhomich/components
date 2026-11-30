// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { vi } from 'vitest'
import { config } from '@vue/test-utils'
import { PrimeVuePlugin } from '@wippy-fe/theme/primevue-plugin'
import { ref } from 'vue'
export const hostProps = ref<Record<string, unknown>>({})
export const hostEmit = vi.fn()
export const hostVisible = ref<boolean | null>(true)
vi.mock('@wippy-fe/proxy', () => ({
  api: { get: vi.fn(), post: vi.fn() },
}))
vi.mock('@wippy-fe/webcomponent-vue', async () => {
  const { onMounted, watch } = await import('vue')
  return {
    useProps: () => hostProps,
    useEvents: () => hostEmit,
    useHostVisibilityRefresh: (task: () => Promise<void>) => {
      onMounted(task)
      watch(hostVisible, (visible, previous) => { if (visible === true && previous === false) void task() })
      return hostVisible
    },
  }
})
config.global.plugins = [PrimeVuePlugin]
config.global.stubs = { teleport: true }
