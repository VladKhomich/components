// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import assert from 'node:assert/strict'
import { readFileSync, readdirSync, existsSync } from 'node:fs'
import { resolve, dirname } from 'node:path'
import { fileURLToPath } from 'node:url'
import { execFileSync } from 'node:child_process'
import { parse } from '../ui/node_modules/yaml/dist/index.js'

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..')
const read = path => readFileSync(resolve(root, path), 'utf8')
const walk = directory => readdirSync(directory, { withFileTypes: true }).flatMap(entry => {
  const path = resolve(directory, entry.name)
  return entry.isDirectory() ? walk(path) : [path]
})
const source = walk(resolve(root, 'src')).filter(path => path.endsWith('.yaml')).map(path => parse(readFileSync(path, 'utf8')))
const entries = source.flatMap(doc => doc.entries.map(entry => ({ ...entry, id: `${doc.namespace}:${entry.name}` })))
const owned = new Map(entries.map(entry => [entry.id, entry]))

const manifest = parse(read('wippy.yaml'))
assert.equal(manifest.module, 'work-planning')
assert.deepEqual(manifest.embed, ['kickside.work.planning:ui_fs'])
for (const pattern of ['test/**', 'test:**', 'wippy.lock', 'build-inputs/**', 'ui/node_modules/**', 'static/*.map']) assert(manifest.exclude.includes(pattern), pattern)

const views = entries.filter(entry => entry.meta?.type === 'view.component')
assert.deepEqual(views.map(entry => entry.id), ['kickside.work.planning:sprints_panel'])
const [panel] = views
assert.equal(panel.meta.announced, true)
assert.equal(panel.meta.auto_register, true)
const bundle = read('static/' + panel.meta.entry_point)
const implementation = bundle.match(/\bimport\(["']\.\/(mount-[^"']+\.js)["']\)/)?.[1]
assert(implementation && existsSync(resolve(root, 'static', implementation)), 'lazy Planning implementation')
assert(!bundle.split('\n').some(line => line.startsWith('import ') && line.includes(implementation)), 'Planning implementation is deferred')
assert.equal(owned.get('kickside.work.planning:ui_static').path, '/' + panel.meta.base_path)
assert.deepEqual(Object.keys(panel.props.properties).sort(), ['board-id', 'can-write', 'sequence'])
assert.deepEqual(Object.keys(panel.events).sort(), ['board-changed', 'error', 'issue-open'])

const ui = JSON.parse(read('ui/package.json'))
assert.equal(ui.wippy.tagName, panel.meta.tag_name)
assert.deepEqual(ui.wippy.props.properties, panel.props.properties)

// The plugin's describe names the same element for Work's board panel slot.
const describe = read('src/binding/plugin.lua')
for (const field of [`id = "${panel.id}"`, 'kind = "panel"', 'target = "board:sprints"', `tag = "${panel.meta.tag_name}"`, 'access = "read"']) {
  assert(describe.includes(field), 'describe placement ' + field)
}

const uiAccess = owned.get('kickside.work.planning.security:member_ui')
assert.deepEqual([...uiAccess.policy.resources].sort(), ['kickside.work.planning:sprints_panel', 'kickside.work.planning:ui_static'])
const moduleAccess = owned.get('kickside.work.planning.security:module_access')
assert(moduleAccess.meta.includes.includes(uiAccess.id))
assert(moduleAccess.policy.resources.includes(panel.id))
const scope = owned.get('kickside.work.planning.security:user_security_scope')
assert.deepEqual(scope.targets.map(target => target.entry).sort(), [moduleAccess.id, ...moduleAccess.meta.includes].sort())
for (const policy of entries.filter(entry => entry.kind === 'security.policy')) {
  assert(policy.policy.resources.every(id => owned.has(id) || !id.startsWith('kickside.work.planning')), policy.id)
}

const installed = JSON.parse(execFileSync(process.env.WIPPY || 'wippy', ['registry', 'list', '--ns', 'kickside.work.planning*', '--json'], { cwd: resolve(root, 'test'), encoding: 'utf8' }))
assert.deepEqual(installed.map(entry => entry.id).sort(), entries.map(entry => entry.id).sort(), 'installed source is current')
console.log(`Module checks passed: ${entries.length} entries, board panel ${panel.meta.tag_name}`)
