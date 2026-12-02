// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { flushPromises, mount } from '@vue/test-utils'
import { afterEach, beforeEach, expect, it, vi } from 'vitest'
import { Failure, issue, posts, schema, serve } from '../test/work'
import SearchPanel from './SearchPanel.vue'

const views = [
  { view_id: 'mine', title: 'Assigned to me', view: { type: 'list' } },
  { view_id: 'everywhere', title: 'All boards', view: { type: 'list', boards: 'readable' } },
  { view_id: 'columns', title: 'Columns', view: { type: 'board', group_by: 'state' } },
]
let answer: (url: string, body: Record<string, any>) => unknown

beforeEach(() => {
  vi.useFakeTimers()
  answer = () => ({ items: [issue('t1', 'Fix login', { priority: 'high', assignee: { kind: 'user', id: 'u1' } })] })
  serve((url, body) => {
    if (url.endsWith('/list_views')) return { views }
    if (url === '/api/v1/principals/resolve') return [{ type: 'user', id: 'u1', label: 'Ada Lovelace' }]
    return answer(url, body)
  })
})
afterEach(() => { vi.useRealTimers() })

function render() {
  return mount(SearchPanel, { props: { board: 'b', schema, sequence: 3 }, attachTo: document.body })
}

async function type(wrapper: ReturnType<typeof render>, text: string) {
  await wrapper.find('input[type="search"]').setValue(text)
  await vi.advanceTimersByTimeAsync(220)
  await flushPromises()
}

it('searches by text with Work’s match and shows each result with status, priority and assignee', async () => {
  const wrapper = render()
  await flushPromises()
  await type(wrapper, '  login ')
  expect(posts('/boards/b/query')).toEqual([{ where: { match: 'login' }, limit: 20, min_seq: 3 }])
  const row = wrapper.find('.search-results-table tbody tr')
  expect(row.text()).toContain('T1')
  expect(row.text()).toContain('Fix login')
  expect(row.text()).toContain('Open')
  expect(row.text()).toContain('High')
  expect(row.text()).toContain('Ada Lovelace')
  await wrapper.find('.search-issue-link').trigger('click')
  expect(wrapper.emitted('open')).toEqual([['t1']])
  wrapper.unmount()
})

it('lists only saved searches that return issues and runs the chosen one', async () => {
  const wrapper = render()
  await flushPromises()
  const select = wrapper.findComponent({ name: 'Select' })
  expect((select.props('options') as { view_id: string }[]).map(row => row.view_id)).toEqual(['mine', 'everywhere'])
  select.vm.$emit('update:modelValue', 'mine')
  await vi.advanceTimersByTimeAsync(0)
  await flushPromises()
  expect(posts('/views/mine/run')).toEqual([{ limit: 20, min_seq: 3 }])
  select.vm.$emit('update:modelValue', 'everywhere')
  await vi.advanceTimersByTimeAsync(0)
  await flushPromises()
  expect(posts('/views/everywhere/run')).toEqual([{ limit: 20 }])
  wrapper.unmount()
})

it('explains an indexing board and retries the same search', async () => {
  answer = () => new Failure(503, 'search_indexing')
  const wrapper = render()
  await flushPromises()
  await type(wrapper, 'login')
  expect(wrapper.find('[role="alert"]').text()).toContain('Search is indexing this board.')
  answer = () => ({ items: [] })
  await wrapper.findAll('[role="alert"] button').find(button => button.text() === 'Retry search')!.trigger('click')
  await flushPromises()
  expect(posts('/boards/b/query')).toHaveLength(2)
  expect(wrapper.text()).toContain('No matching issues.')
  wrapper.unmount()
})

it('keeps verified rows and uses the cursor from a partial result', async () => {
  const cursor = { offset: 20 }
  answer = (_, body) => body.after
    ? { items: [issue('t2', 'Fix logout')], incomplete: true }
    : { items: [issue('t1', 'Fix login')], after: cursor, incomplete: true }
  const wrapper = render()
  await flushPromises()
  await type(wrapper, 'login')
  expect(wrapper.text()).toContain('Search returned partial results. Try a narrower search.')
  await wrapper.findAll('button').find(button => button.text() === 'Load more')!.trigger('click')
  await flushPromises()
  expect(posts('/boards/b/query').at(-1)).toMatchObject({ after: cursor })
  expect(wrapper.find('.search-results-table').text()).toContain('Fix login')
  expect(wrapper.find('.search-results-table').text()).toContain('Fix logout')
  wrapper.unmount()
})

it('refuses an incomplete page while Work is reindexing', async () => {
  answer = () => ({ items: [issue('t1', 'Fix login')], incomplete: true, reindexing: true })
  const wrapper = render()
  await flushPromises()
  await type(wrapper, 'login')
  expect(wrapper.get('[role="alert"]').text()).toContain('work_read_incomplete')
  expect(wrapper.find('.search-results-table').exists()).toBe(false)
  wrapper.unmount()
})
