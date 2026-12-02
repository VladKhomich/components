// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import assert from 'node:assert/strict'
import { readFile } from 'node:fs/promises'
import { test } from 'node:test'

const root = new URL('../', import.meta.url)
const read = file => readFile(new URL(file, root), 'utf8')

test('the Kanban static server is a host requirement that defaults to the application gateway', async () => {
  const entries = await read('src/_index.yaml')
  const requirement = entries.split('- name: ui_server\n')[1]?.split('\n- name: ')[0]
  assert.ok(requirement)
  assert.match(requirement, /value_kind: http\.service/)
  assert.match(requirement, /^\s+default: app:gateway$/m)
})

test('member discovery keeps registry and page access separate', async () => {
  const entries = await read('src/security/_index.yaml')
  const discovery = entries.split('- name: module_access\n')[1]?.split('\n- name: ')[0]
  assert.match(discovery, /actions: \[registry.get, registry.find\]/)
  const pageAccess = entries.split('- name: page_access\n')[1]?.split('\n- name: ')[0]
  assert.match(pageAccess, /resources: \['kickside.work.kanban:page'\]/)
  assert.match(pageAccess, /actions: \[access\]/)
})

test('the built portable component agrees with the registry entry and the pinned import map', async () => {
  const [entries, manifest, bundle, importMap] = await Promise.all([
    read('src/_index.yaml'), read('static/wippy-meta.json').then(JSON.parse),
    read('static/index.js'), read('ui/wippy-import-map.json').then(JSON.parse),
  ])
  assert.match(entries, /announced: true\s+auto_register: true/)
  assert.ok(entries.includes(`tag_name: ${manifest.wippy.tagName}`))
  assert.ok(entries.includes('entry_point: index.js'))
  assert.equal(manifest.wippy.props.properties.route.type, 'string')
  assert.match(bundle, /export\s*\{[\s\S]*?\bas webComponent\b[\s\S]*?\}/)
  assert.match(bundle, /\bimport\.meta\.url\b/)

  const files = new Map([['index.js', bundle]])
  async function source(file) {
    if (!files.has(file)) files.set(file, await read('static/' + file))
    return files.get(file)
  }
  async function closure(roots) {
    const visited = new Set(roots)
    for (const file of visited) {
      const code = await source(file)
      for (const [, specifier] of code.matchAll(/^import (?:[^\n]+? from\s+)?["']([^"']+)["']/gm)) {
        if (specifier.startsWith('./')) visited.add(specifier.slice(2))
        else assert.ok(Object.hasOwn(importMap.imports, specifier), `Unexpected import ${specifier} in ${file}`)
      }
    }
    return visited
  }
  const eager = await closure(['index.js'])
  const lazy = new Set()
  async function dynamicImports(files) {
    for (const file of files) {
      for (const [, chunk] of (await source(file)).matchAll(/\bimport\(["']\.\/([^"']+)["']\)/g)) {
        if (lazy.has(chunk)) continue
        lazy.add(chunk)
        await dynamicImports(await closure([chunk]))
      }
    }
  }
  await dynamicImports(eager)
  for (const file of [...eager, ...lazy]) assert.doesNotMatch(await source(file), /["']\.\/index\.js["']/, `${file} imports the entry`)
  for (const component of ['kanban-page', 'IssueDrawer', 'CreateIssue', 'NewBoardDialog', 'BacklogTable']) {
    assert.ok([...lazy].some(chunk => chunk.startsWith(component + '-')), `Missing lazy chunk for ${component}`)
    assert.ok([...eager].every(chunk => !chunk.startsWith(component + '-')), `${component} is loaded with the entry`)
  }
})
