// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { flushPromises, mount } from '@vue/test-utils'
import { beforeEach, expect, it } from 'vitest'
import { hostEmit, hostProps, hostVisible } from '../test/setup'
import { Failure, issue, membership, periodState, posts, schema, serve, sprint } from '../test/work'
import SprintsRoot from './SprintsRoot.vue'

let denied = false

beforeEach(() => {
  denied = false
  hostEmit.mockReset()
  hostVisible.value = true
  hostProps.value = { boardId: 'b', canWrite: true, sequence: 4 }
  serve((url, body) => {
    if (url.endsWith('/get_schema')) return denied ? new Failure(404, 'not_found') : { compiled: schema }
    if (body.group_by) return { groups: [] }
    if (periodState(body)) return { items: periodState(body) === 'active' ? [sprint('s1', 'Sprint 1', 'active')] : [] }
    if (membership(body)) return { items: [issue('i1', 'Write the plan')] }
    if (url.endsWith('/plan_close')) return { snapshot: { members: [] }, token: 't' }
    return { applied: true, outcomes: [{ status: 'applied' }], seq: 12 }
  })
})

it('reads the board named by board-id and reports an opened issue through issue-open', async () => {
  const wrapper = mount(SprintsRoot, { attachTo: document.body })
  await flushPromises()
  expect(posts('/boards/b/get_schema')).toHaveLength(1)
  await wrapper.find('.planning-issue-link').trigger('click')
  expect(hostEmit).toHaveBeenCalledWith('issue-open', { itemId: 'i1' })
  wrapper.unmount()
})

it('reports a closed sprint through board-changed with the committed sequence', async () => {
  const wrapper = mount(SprintsRoot, { attachTo: document.body })
  await flushPromises()
  await wrapper.find('.planning-sprint-close').trigger('click')
  await flushPromises()
  ;[...document.body.querySelectorAll('button')].filter(button => button.textContent === 'Close sprint').at(-1)!.click()
  await flushPromises()
  expect(hostEmit).toHaveBeenCalledWith('board-changed', { seq: 12 })
  wrapper.unmount()
})

it('reports an unavailable board through error', async () => {
  denied = true
  const wrapper = mount(SprintsRoot, { attachTo: document.body })
  await flushPromises()
  expect(hostEmit).toHaveBeenCalledWith('error', { message: 'That board or issue is no longer available.' })
  wrapper.unmount()
})

it('reloads the schema and sprints when the host shows the panel again', async () => {
  const wrapper = mount(SprintsRoot, { attachTo: document.body })
  await flushPromises()
  const reads = posts('/query').length
  hostVisible.value = false
  await flushPromises()
  hostVisible.value = true
  await flushPromises()
  expect(posts('/get_schema')).toHaveLength(2)
  expect(posts('/query').length).toBeGreaterThan(reads)
  wrapper.unmount()
})
