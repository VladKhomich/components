// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { flushPromises, mount } from '@vue/test-utils'
import { beforeEach, expect, it } from 'vitest'
import { issue, membership, periodState, posts, schema, serve, sprint } from '../test/work'
import SprintsPanel from './SprintsPanel.vue'

const active = sprint('s1', 'Sprint 1', 'active')
const upcoming = sprint('s2', 'Sprint 2', 'planned')
const closed = sprint('s0', 'Sprint 0', 'closed')

beforeEach(() => {
  serve((url, body) => {
    if (!url.endsWith('/boards/b/query')) throw new Error('unexpected ' + url)
    if (body.group_by === 'planning_sprint') return { groups: [
      { value: { board: 'b', item: 's1' }, count: 2, measures: { points: 8 } },
      { value: null, count: 1, measures: { points: 3 } },
    ] }
    const state = periodState(body)
    if (state) return { items: { active: [active], planned: [upcoming], closed: [closed] }[state] }
    const member = membership(body)
    if (member?.op === 'is_null') return { items: [issue('i3', 'Backlog idea', 3)] }
    if (member?.value?.item === 's1') return { items: [issue('i1', 'Write the plan', 5), issue('i2', 'Review it', 3)] }
    return { items: [] }
  })
})

function render(canWrite = true) {
  return mount(SprintsPanel, { props: { board: 'b', canWrite, schema, sequence: 7 }, attachTo: document.body })
}

it('lists active and upcoming sprints, then the backlog, then closed sprints with their totals', async () => {
  const wrapper = render()
  await flushPromises()
  const groups = wrapper.findAll('[data-sprint]')
  expect(groups.map(group => group.attributes('data-sprint'))).toEqual(['s1', 's2', 'backlog', 's0'])
  expect(groups[0]!.text()).toContain('Sprint 1')
  expect(groups[0]!.text()).toContain('Active')
  expect(groups[0]!.text()).toContain('2 issues · 8 pts')
  expect(groups[1]!.text()).toContain('Upcoming')
  expect(groups[1]!.text()).toContain('0 issues')
  expect(groups[2]!.text()).toContain('1 issue · 3 pts')
  expect(groups[3]!.text()).toContain('Closed')
  for (const body of posts('/query')) expect(body.min_seq).toBe(7)
  wrapper.unmount()
})

it('opens the active sprint with its members and lets a member open in the host', async () => {
  const wrapper = render()
  await flushPromises()
  const rows = wrapper.findAll('.planning-issue-link')
  expect(rows.map(row => row.attributes('aria-label'))).toEqual(['I1 Write the plan', 'I2 Review it'])
  expect(wrapper.text()).toContain('Points')
  await rows[0]!.trigger('click')
  expect(wrapper.emitted('open')).toEqual([['i1']])
  wrapper.unmount()
})

it('loads backlog members when the backlog group opens', async () => {
  const wrapper = render()
  await flushPromises()
  await wrapper.find('[data-sprint="backlog"] button').trigger('click')
  await flushPromises()
  expect(membership(posts('/query').at(-1)!)).toEqual({ field: 'planning_sprint', op: 'is_null', value: true })
  expect(wrapper.find('[data-sprint="backlog"]').text()).toContain('Backlog idea')
  wrapper.unmount()
})

it('offers Close sprint on the active sprint to board editors only', async () => {
  const editor = render()
  await flushPromises()
  expect(editor.find('.planning-sprint-close').exists()).toBe(true)
  editor.unmount()
  const reader = render(false)
  await flushPromises()
  expect(reader.find('.planning-sprint-close').exists()).toBe(false)
  reader.unmount()
})
