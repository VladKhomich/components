// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { flushPromises, mount } from '@vue/test-utils'
import { expect, it } from 'vitest'
import { Failure, posts, serve, sprint } from '../test/work'
import SprintClose from './SprintClose.vue'

const active = sprint('s1', 'Sprint 1', 'active')
const next = sprint('s2', 'Sprint 2', 'planned')
const snapshot = { board_id: 'b', sprint_id: 's1', head: 3, generation: 1, sprint_version: 2, members: [{ item_id: 'i1', version: 1 }] }

function render(canWrite = true) {
  return mount(SprintClose, {
    props: { board: 'b', sprint: active, destinations: [next, active], defaultDestination: 's2', canWrite },
    attachTo: document.body,
  })
}

it('previews the closure into the default destination and closes with the preview unchanged', async () => {
  serve(url => url.endsWith('/plan_close') ? { snapshot, token: 'tok' } : { applied: true, outcomes: [{ status: 'applied' }], seq: 9 })
  const wrapper = render()
  await flushPromises()
  expect(posts('/sprints/plan_close')).toEqual([{ board_id: 'b', sprint_id: 's1', rollover_id: 's2' }])
  expect(document.body.textContent).toContain('1 unfinished issue will move to Sprint 2.')
  const close = [...document.body.querySelectorAll('button')].find(button => button.textContent?.includes('Close sprint'))!
  close.click()
  await flushPromises()
  const [body] = posts('/sprints/close')
  expect(body).toMatchObject({ snapshot, token: 'tok' })
  expect(typeof body!.key).toBe('string')
  expect(wrapper.emitted('changed')).toEqual([[9]])
  wrapper.unmount()
})

it('previews again for Backlog when the rollover choice changes', async () => {
  serve(() => ({ snapshot: { ...snapshot, members: [] }, token: 'tok' }))
  const wrapper = render()
  await flushPromises()
  ;(wrapper.vm as unknown as { $: { setupState: { destination?: string } } }).$.setupState.destination = undefined
  await flushPromises()
  expect(posts('/sprints/plan_close').at(-1)).toEqual({ board_id: 'b', sprint_id: 's1', rollover_id: undefined })
  expect(document.body.textContent).toContain('0 unfinished issues will move to Backlog.')
  wrapper.unmount()
})

it('explains a stale preview and asks for a fresh one', async () => {
  serve(url => url.endsWith('/plan_close') ? { snapshot, token: 'tok' } : new Failure(409, 'planning_snapshot_stale'))
  const wrapper = render()
  await flushPromises()
  ;[...document.body.querySelectorAll('button')].find(button => button.textContent?.includes('Close sprint'))!.click()
  await flushPromises()
  const alert = document.body.querySelector('[role="alert"]')!
  expect(alert.textContent).toContain('The board changed. Review a fresh preview before closing the sprint.')
  expect([...alert.querySelectorAll('button')].some(button => button.textContent?.includes('Preview again'))).toBe(true)
  expect(wrapper.emitted('changed')).toBeUndefined()
  wrapper.unmount()
})

it('explains a refused preview', async () => {
  serve(() => new Failure(409, 'planning_rollover_limit'))
  const wrapper = render()
  await flushPromises()
  expect(document.body.querySelector('[role="alert"]')!.textContent).toContain('reduce the total below 200')
  wrapper.unmount()
})

it('retries an unanswered closure with the same key', async () => {
  let attempt = 0
  serve(url => url.endsWith('/plan_close') ? { snapshot, token: 'tok' }
    : ++attempt === 1 ? new Failure(503, 'unavailable', true) : { applied: true, outcomes: [{ status: 'applied' }], seq: 10 })
  const wrapper = render()
  await flushPromises()
  const button = () => [...document.body.querySelectorAll('button')].find(row => /Close sprint|Retry closure/.test(row.textContent ?? ''))!
  button().click()
  await flushPromises()
  expect(button().textContent).toContain('Retry closure')
  button().click()
  await flushPromises()
  const keys = posts('/sprints/close').map(body => body.key)
  expect(keys).toHaveLength(2)
  expect(keys[0]).toBe(keys[1])
  expect(wrapper.emitted('changed')).toEqual([[10]])
  wrapper.unmount()
})

it('previews nothing for a reader', async () => {
  serve(() => ({ snapshot, token: 'tok' }))
  const wrapper = render(false)
  await flushPromises()
  expect(posts('/sprints/plan_close')).toEqual([])
  wrapper.unmount()
})
