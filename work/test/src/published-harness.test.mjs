// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import assert from 'node:assert/strict'
import { readFile } from 'node:fs/promises'
import { test } from 'node:test'
import { parseYamlDocuments } from '../../../scripts/module-rules.mjs'

test('Work harness replaces only modules in this repository', async () => {
  const config = await readFile(new URL('../.wippy.yaml', import.meta.url), 'utf8')
  const replacements = config.split('  replacements:\n')[1].split(/^\S/m)[0]
  const entries = replacements.trim().split('\n').map(line => {
    const [, name, target] = line.match(/^\s*(kickside\/[^:]+):\s*(\S+)$/)
    return [name, target]
  })
  assert.deepEqual(Object.fromEntries(entries), {
    'kickside/work': '..',
    'kickside/work-agent-queue': '../../work-agent-queue',
    'kickside/agent-onboarding': '../../agent-onboarding',
    'kickside/sso': '../../sso',
    'kickside/dashboard': '../../dashboard',
  })
})

test('Planning mounts the existing sprint paths independently of Work', async () => {
  const [work, planning, api] = await parseYamlDocuments(await Promise.all([
    readFile(new URL('../../src/_index.yaml', import.meta.url), 'utf8'),
    readFile(new URL('../../../work-planning/src/_index.yaml', import.meta.url), 'utf8'),
    readFile(new URL('../../../work-planning/src/api/_index.yaml', import.meta.url), 'utf8'),
  ]))
  const endpoints = ['plan_close', 'close'].map(name => ({
    name: name + '.endpoint', path: '/work/sprints/' + name, method: 'POST',
  }))
  const router = planning.entries.find(entry => entry.name === 'api_router')
  assert.ok(router, 'Planning declares the authenticated router requirement')
  assert.equal(router.default, undefined)
  assert.equal(router.targets.length, 8)
  for (const endpoint of endpoints) {
    const entry = api.entries.find(entry => entry.name === endpoint.name && entry.kind === 'http.endpoint')
    assert.ok(entry, endpoint.name)
    assert.equal(entry.path, endpoint.path)
    assert.equal(entry.method, endpoint.method)
    assert.ok(router.targets.some(target => target.entry === api.namespace + ':' + endpoint.name &&
      target.path === '.meta.router'))
  }

  const workRouter = work.entries.find(entry => entry.name === 'api_router')
  assert.ok(!workRouter.targets.some(({ entry }) => entry.startsWith('kickside.work.api.sprints:')))
  assert.equal(workRouter.default, undefined)
  assert.ok(!work.entries.some(entry => entry.component === 'kickside/work-planning'))
})
