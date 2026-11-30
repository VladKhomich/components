// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { flushPromises, mount } from '@vue/test-utils'
import { beforeEach, expect, it } from 'vitest'
import { hostEmit, hostProps, hostVisible } from '../test/setup'
import { Failure, posts, schema, serve } from '../test/work'
import SearchRoot from './SearchRoot.vue'

let lost = false

beforeEach(() => {
  lost = false
  hostEmit.mockReset()
  hostVisible.value = true
  hostProps.value = { boardId: 'b', canWrite: false, sequence: 2 }
  serve(url => {
    if (url.endsWith('/get_schema')) return lost ? new Failure(404, 'not_found') : { compiled: schema }
    if (url.endsWith('/list_views')) return { views: [] }
    return { items: [] }
  })
})

it('reads the board named by board-id and its saved searches', async () => {
  const wrapper = mount(SearchRoot, { attachTo: document.body })
  await flushPromises()
  expect(posts('/boards/b/get_schema')).toHaveLength(1)
  expect(posts('/boards/b/list_views')).toHaveLength(1)
  expect(wrapper.find('input[type="search"]').exists()).toBe(true)
  wrapper.unmount()
})

it('reports an unavailable board through error', async () => {
  lost = true
  const wrapper = mount(SearchRoot, { attachTo: document.body })
  await flushPromises()
  expect(hostEmit).toHaveBeenCalledWith('error', { message: 'That board or issue is no longer available.' })
  wrapper.unmount()
})

it('reloads saved searches when the host shows the panel again', async () => {
  const wrapper = mount(SearchRoot, { attachTo: document.body })
  await flushPromises()
  hostVisible.value = false
  await flushPromises()
  hostVisible.value = true
  await flushPromises()
  expect(posts('/get_schema')).toHaveLength(2)
  expect(posts('/list_views')).toHaveLength(2)
  wrapper.unmount()
})
