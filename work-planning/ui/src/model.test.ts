// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { expect, it } from 'vitest'
import { checkedWrite, closeRequest, KeyedWrite, problem, sprintMemberQuery, sprintTotalsQuery } from './model'
import { ApiError } from './work'

it('sends Planning’s unchanged snapshot and token with the command key', () => {
  const snapshot = { board_id: 'b', generation: 1, members: [{ item_id: 'i', version: 6 }] }
  const body = closeRequest({ snapshot, token: 'preview' }, 'retry-key')
  expect(body).toEqual({ snapshot, token: 'preview', key: 'retry-key' })
  expect(body.snapshot).toBe(snapshot)
})

it('loads one membership page scoped to the selected sprint or backlog', () => {
  expect(sprintMemberQuery('b', 's', 'opaque')).toMatchObject({
    where: { and: [{ field: 'type', op: 'nin', value: ['sprint', 'milestone'] },
      { field: 'planning_sprint', op: 'eq', value: { board: 'b', item: 's' } }] },
    after: 'opaque',
  })
  expect(sprintMemberQuery('b', undefined).where).toMatchObject({
    and: [{ field: 'type' }, { field: 'planning_sprint', op: 'is_null', value: true }],
  })
})

it('groups issue counts by sprint and sums story points only when the board estimates them', () => {
  expect(sprintTotalsQuery(true, 'next')).toMatchObject({ group_by: 'planning_sprint', group_after: 'next',
    measures: [{ id: 'points', op: 'sum', field: 'story_points' }] })
  expect(sprintTotalsQuery(false)).not.toHaveProperty('measures')
})

it('explains each Planning refusal in user terms', () => {
  for (const code of ['planning_snapshot_stale', 'planning_sprint_inactive', 'planning_rollover_ineligible', 'planning_write_required',
    'planning_close_denied', 'planning_rollover_limit', 'planning_visibility_limit']) {
    const { message } = problem(new ApiError({ details: { code } }, 'Sprint closure', 409))
    expect(message).not.toMatch(/planning_|failed/)
  }
  expect(problem(new ApiError({ details: { code: 'planning_rollover_limit' } }, 'x', 409)).message).toMatch(/below 200/)
})

it('treats a refused closure outcome as a failure', () => {
  expect(() => checkedWrite({ applied: false, outcomes: [{ status: 'refused', findings: [{ code: 'planning_sprint_inactive' }] }] }))
    .toThrow(ApiError)
  expect(checkedWrite({ applied: true, outcomes: [{ status: 'applied' }], seq: 4 }).seq).toBe(4)
})

it('repeats an uncertain closure with the same key and forgets it after a refusal', async () => {
  const keys: string[] = []
  let answer: () => unknown = () => { throw new ApiError({}, 'x', 503) }
  const write = new KeyedWrite<{ token: string }, unknown>(async body => { keys.push(body.key); return answer() }, () => 'k' + keys.length)
  await expect(write.submit({ token: 't' })).rejects.toThrow()
  expect(write.uncertain).toBe(true)
  answer = () => { throw new ApiError({ details: { code: 'planning_snapshot_stale' } }, 'x', 409) }
  await expect(write.submit({ token: 't' })).rejects.toThrow()
  expect(keys).toEqual(['k0', 'k0'])
  expect(write.uncertain).toBe(false)
})
