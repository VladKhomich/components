// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import assert from 'node:assert/strict'
import { readFile, readdir, mkdtemp, writeFile, rm, mkdir } from 'node:fs/promises'
import { spawn } from 'node:child_process'
import { once } from 'node:events'
import { dirname, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { test } from 'node:test'

const root = resolve(dirname(fileURLToPath(import.meta.url)), '../..')
const rulesPath = resolve(root, '../scripts/module-rules.mjs')
const handler = (name) => ({ id: `kickside.work.api:${name}`, kind: 'function.lua', method: 'handler' })
const endpoint = (name, func = name) => ({ id: `kickside.work.api:${name}.endpoint`, kind: 'http.endpoint', func })

test('saved-view title commands publish the owner or board ADMIN requirement', async () => {
  const { parseYamlDocuments } = await import(rulesPath)
  const [document] = await parseYamlDocuments([await readFile(resolve(root, 'src/_index.yaml'), 'utf8')])
  const methods = document.entries.find(entry => entry.name === 'view').methods
  assert.match(methods.find(method => method.name === 'rename').description, /owner or a board administrator/)
  const save = methods.find(method => method.name === 'save').description
  assert.match(save, /view WRITE/)
  assert.match(save, /title.*owner or.*board ADMIN/i)
})

test('requirement literal types are declared under value_type', async () => {
  const { parseYamlDocuments } = await import(rulesPath)
  const source = resolve(root, 'src')
  const paths = (await readdir(source, { recursive: true })).filter(path => /\.ya?ml$/.test(path))
  const documents = await parseYamlDocuments(await Promise.all(paths.map(path => readFile(resolve(source, path), 'utf8'))))
  const literalTypes = new Set(['boolean', 'number', 'integer', 'string', 'object', 'array'])
  for (const document of documents) {
    for (const entry of document.entries || []) {
      if (entry.kind !== 'ns.requirement') continue
      assert.ok(!literalTypes.has(entry.meta?.value_kind), `${document.namespace}:${entry.name} must declare literal types under meta.value_type`)
    }
  }
})

async function luaFiles(directory) {
  const paths = []
  for (const item of await readdir(directory, { withFileTypes: true })) {
    const path = resolve(directory, item.name)
    if (item.isDirectory()) paths.push(...await luaFiles(path))
    else if ((item.isFile() || item.isSymbolicLink()) && path.endsWith('.lua')) paths.push(path)
  }
  return paths
}

test('executes the installed Work sources without harness copies', async () => {
  const sources = new Set(await Promise.all((await luaFiles(resolve(root, 'src'))).map(path => readFile(path, 'utf8'))))
  const copies = []
  for (const path of await luaFiles(resolve(root, 'test/src'))) {
    if (sources.has(await readFile(path, 'utf8'))) copies.push(path.slice(root.length + 1))
  }
  assert.deepEqual(copies.sort(), [])
})

test('leaves installed Work settings and private entries intact', async () => {
  const { parseYamlDocuments } = await import(rulesPath)
  const [config] = await parseYamlDocuments([await readFile(resolve(root, 'test/.wippy.yaml'), 'utf8')])
  assert.deepEqual(Object.keys(config.override).filter(key => !key.endsWith(':contracts')), [])
})

test('retention uses the owner callback without a subscriber or notification authority', async () => {
  const { parseYamlDocuments } = await import(rulesPath)
  for (const path of ['src/_index.yaml', 'src/persist/_index.yaml', 'src/jobs/_index.yaml']) {
    const [document] = await parseYamlDocuments([await readFile(resolve(root, path), 'utf8')])
    for (const entry of document.entries) {
      assert.notEqual(entry.name, 'process_host', path)
      assert.ok(!entry.name.startsWith('settings_changed'), path)
      assert.ok(!Object.values(entry.imports || {}).includes('kickside.core.retention:notifier'), path)
      assert.ok(!JSON.stringify(entry.security || {}).includes('kickside.core.retention:notify_access'), path)
    }
  }
})

test('the Work harness exercises retention with the installed sweeper and explicit cutoffs', async () => {
  const violations = []
  const harness = resolve(root, 'test')
  const paths = (await readdir(harness, { recursive: true }))
    .filter(path => !path.startsWith('.wippy/') && /\.(lua|ya?ml)$/.test(path))
  for (const path of paths) {
    const source = await readFile(resolve(harness, path), 'utf8')
    if (/kickside\.core\.(?:retention:prune|retention\.service:(?:runner|sweeper\.service))\b|kickside\.core:policy:meta\.retention/.test(source)) {
      violations.push(`${path}: private Core retention or override`)
    }
    if (/\bUPDATE\s+kickside_work_\w+\s+SET\s+[^;"\n]*\b\w+_at\s*=/i.test(source)) {
      violations.push(`${path}: rewritten timestamps`)
    }
    if (/\bINSERT\s+INTO\s+kickside_work_job\s*\([^)]*\bfailed_at\b/i.test(source)) {
      violations.push(`${path}: fabricated job failure age`)
    }
    if (/\bDELETE\s+FROM\s+kickside_event\b/i.test(source)) violations.push(`${path}: deleted Core events`)
    if (/\b(?:SET\s+tombstone_floor_seq|UPDATE\s+kickside_work_retention|INSERT\s+INTO\s+kickside_work_visibility)\b/i.test(source)) {
      violations.push(`${path}: fabricated retention state`)
    }
    if (/\btime\.after\(remaining\)/.test(source)) violations.push(`${path}: wait for eligibility`)
  }
  assert.deepEqual(violations, [])
})





test('Work keeps component storage private throughout its source tree', async () => {
  for (const path of await luaFiles(resolve(root, 'src'))) {
    assert.doesNotMatch(await readFile(path, 'utf8'), /kickside_components/, path)
  }
})

test('orphan-prefix retention keeps component storage and deletion private', async () => {
  const source = await readFile(resolve(root, 'src/persist/retention_repo.lua'), 'utf8')
  const release = source.slice(source.indexOf('function M.remove_prefix('))
  assert.doesNotMatch(release, /kickside_components|component\.system_delete/)
})

test('retention leaves deletion continuation to the platform job', async () => {
  const source = await readFile(resolve(root, 'src/jobs/owner.lua'), 'utf8')
  assert.doesNotMatch(source, /system_delete|rows\.pending/)
})

test('endpoints grow with the registry and each handler has exactly one route', async () => {
  const { checkEndpoints } = await import(rulesPath)
  const entries = Array.from({ length: 41 }, (_, index) => [handler(`method${index}`), endpoint(`method${index}`)]).flat()
  assert.deepEqual(checkEndpoints(entries), [])
  assert.match(checkEndpoints([...entries, handler('unreachable')]).join('\n'), /unreachable.*exactly one endpoint/)
  assert.match(checkEndpoints([...entries, endpoint('duplicate', 'method0')]).join('\n'), /method0.*exactly one endpoint/)
})

test('every endpoint resolves a local or qualified handler function', async () => {
  const { checkEndpoints } = await import(rulesPath)
  assert.deepEqual(checkEndpoints([handler('read'), endpoint('read', 'kickside.work.api:read')]), [])
  const named = { ...handler('read'), method: 'read', source: 'file://handlers.lua' }
  assert.deepEqual(checkEndpoints([named, endpoint('read')], { namedHandlers: true }), [])
  assert.match(checkEndpoints([named], { namedHandlers: true }).join('\n'), /read.*exactly one endpoint/)
  for (const entry of [undefined, { id: 'kickside.work.api:read', kind: 'library.lua' }, { ...handler('read'), method: 'run' }]) {
    assert.match(checkEndpoints([endpoint('read'), ...entry ? [entry] : []]).join('\n'), /read.endpoint.*handler/)
  }
})

test('dependency ranges belong to their parsed entry regardless of YAML field order', async () => {
  const { parseYamlDocuments, checkDependencies } = await import(rulesPath)
  const [document] = await parseYamlDocuments([`namespace: kickside.work
entries:
- name: before
  version: '*'
  kind: ns.dependency
- name: after
  kind: ns.dependency
  meta:
    comment: a nested version does not replace the entry version
    version: 1.0.0
  version: "^1.0"
- {name: inline, kind: ns.dependency, version: '~2.0'}
`])
  assert.deepEqual(checkDependencies(document.entries), [])
  assert.equal(checkDependencies([{ name: 'exact', kind: 'ns.dependency', version: '1.0.0' }]).length, 1)
  assert.equal(checkDependencies([{ name: 'missing', kind: 'ns.dependency', meta: { version: '*' } }]).length, 1)
  assert.equal(checkDependencies([{ name: 'range', kind: 'ns.dependency', version: '*' }, { name: 'missing', kind: 'ns.dependency' }]).length, 1)
})

test('every Lua type declaration lives in its directory types.lua', async () => {
  const misplaced = []
  for (const path of await luaFiles(resolve(root, 'src'))) {
    if (!path.endsWith('/types.lua') && /^type\s/m.test(await readFile(path, 'utf8'))) misplaced.push(path)
  }
  assert.deepEqual(misplaced, [])
})

test('consolidated type libraries have one import alias per dependency', async () => {
  const { parseYamlDocuments } = await import(rulesPath)
  async function check(directory) {
    for (const item of await readdir(directory, { withFileTypes: true })) {
      const path = resolve(directory, item.name)
      if (item.isDirectory()) await check(path)
      else if (/\.ya?ml$/.test(path)) {
        const [document] = await parseYamlDocuments([await readFile(path, 'utf8')])
        for (const entry of document.entries) {
          const dependencies = Object.values(entry.imports || {})
          assert.equal(new Set(dependencies).size, dependencies.length, `${document.namespace}:${entry.name} imports one dependency under multiple aliases`)
        }
      }
    }
  }
  await check(resolve(root, 'src'))
})

test('contracts and adapter schemas share the generated vocabulary', async () => {
  const { run } = await import(rulesPath)
  await run('node', [resolve(root, 'scripts/generate-contracts.mjs'), '--check'])
})

test('contract generation needs no Lua implementation files', async () => {
  const { run } = await import(rulesPath)
  const cache = resolve(root, 'test/.wippy')
  await mkdir(cache, { recursive: true })
  const directory = await mkdtemp(resolve(cache, 'contract-generator-'))
  try {
    const generator = 'scripts/generate-contracts.mjs'
    const source = 'contract-sources/vocabulary.json'
    const vocabulary = JSON.parse(await readFile(resolve(root, source), 'utf8'))
    await mkdir(resolve(directory, 'src/domain'), { recursive: true })
    for (const path of [generator, source, 'src/_index.yaml', ...Object.keys(vocabulary.adapters)]) {
      const target = resolve(directory, path)
      await mkdir(dirname(target), { recursive: true })
      await writeFile(target, await readFile(resolve(root, path)))
    }
    await run('node', [resolve(directory, generator)])
    await run('node', [resolve(directory, generator), '--check'])
  } finally {
    await rm(directory, { recursive: true })
  }
})

test('operation descriptions and declaration enums match their owning dispatch sets', async () => {
  const { parseYamlDocuments } = await import(rulesPath)
  const [document] = await parseYamlDocuments([await readFile(resolve(root, 'src/_index.yaml'), 'utf8')])
  const methods = Object.fromEntries(document.entries.find(entry => entry.name === 'board').methods.map(method => [method.name, JSON.parse(method.input_schemas[0].definition)]))
  assert.deepEqual(methods.plugin_feed.required, ['board_id', 'plugin', 'attachment_id', 'projection_id', 'kind'])
  assert.match(methods.update.properties.key_prefix.description, /prefix_immutable/)
  assert.equal(methods.get_time_in_state.properties.after?.type, 'integer')
  assert.match(methods.get_time_in_state.properties.field.description, /category/)
  assert.match(methods.query.properties.cross_after.properties.id.description, /marker.*WorkFindItems/)
  assert.doesNotMatch(methods.report.properties.outputs.description, /omit for an empty/)
  assert.match(methods.apply.properties.key.description, /255 bytes/)
  assert.equal(methods.create.properties.idempotency_key.description, methods.apply.properties.key.description)
  assert.equal(methods.bulk.properties.ops_template.items.properties.item.type, undefined)
  assert.match(methods.bulk.properties.ops_template.items.properties.item.description, /bulk_template_item/)
  const [tools] = await parseYamlDocuments([await readFile(resolve(root, 'src/traits/_index.yaml'), 'utf8')])
  assert.match(tools.entries.find(entry => entry.name === 'create_board').meta.llm_description, /Work administration capability/)
  const { operation_batch: batchVocabulary } = JSON.parse(await readFile(resolve(root, 'contract-sources/vocabulary.json'), 'utf8'))
  const kinds = batchVocabulary.operations.toSorted()
  const constants = await readFile(resolve(root, 'src/domain/consts.lua'), 'utf8')
  const constantSet = name => [...constants.match(new RegExp(`M\\.${name} = \\{([^}]+)\\}`))[1].matchAll(/\b(\w+) = true/g)].map(match => match[1]).sort()
  const approval = await readFile(resolve(root, 'src/command/process_approval.lua'), 'utf8')
  const decisions = [...approval.match(/if decision ~= [^\n]+ then/)[0].matchAll(/decision ~= "([^"]+)"/g)].map(match => match[1]).sort()
  assert.deepEqual(methods.apply.properties.ops.items.properties.op.description.match(/Accepted: ([^.]+)\./)[1].split(', ').sort(), kinds)
  assert.deepEqual(methods.bulk.properties.ops_template.items.properties.op.description.match(/Accepted: ([^.]+)\./)[1].split(', ').sort(), kinds.filter(kind => kind !== 'create'))
  assert.deepEqual(methods.apply.properties.ops.items.properties.op.enum.toSorted(), kinds)
  assert.deepEqual(methods.bulk.properties.ops_template.items.properties.op.enum.toSorted(), kinds.filter(kind => kind !== 'create'))
  for (const batch of [methods.apply.properties.ops, methods.bulk.properties.ops_template]) {
    assert.equal(batch.minItems, 1)
    assert.equal(batch.maxItems, batchVocabulary.max_ops)
    assert.equal(batch.items.properties.op.type, 'string')
    assert.ok(batch.items.required.includes('op'))
  }
  for (const node of [methods.apply.properties.ops.items, methods.bulk.properties.ops_template.items]) {
    for (const key of ['target', 'mentions', 'after', 'before', 'parent', 'body', 'state', 'transition', 'type', 'expect_version', 'decision', 'outcome', 'region']) assert.equal(node.properties[key].type, undefined, key)
    assert.deepEqual(node.properties.mentions.description.match(/Accepted kinds: ([^.]+)\./)[1].split(', ').sort(), constantSet('PRINCIPAL_KINDS'))
    assert.deepEqual(node.properties.outcome.description.match(/Accepted: ([^.]+)\./)[1].split(', ').sort(), constantSet('STAGE_OUTCOMES'))
    assert.deepEqual(node.properties.decision.description.match(/Accepted: ([^.]+)\./)[1].split(', ').sort(), decisions)
  }
  const sets = Object.fromEntries(['FORMS', 'CARDINALITIES', 'INDEXES', 'CATEGORIES', 'STATE_KINDS', 'MIGRATIONS', 'PRINCIPAL_KINDS', 'STAGE_OUTCOMES'].map(name => {
    const body = constants.match(new RegExp(`M\\.${name} = \\{([^}]+)\\}`))[1]
    return [name, [...body.matchAll(/\b(\w+) = true/g)].map(match => match[1]).sort()]
  }))
  function enums(node, path, parent) {
    const name = path.at(-1)
    const constant = ({ form: 'FORMS', index: 'INDEXES', category: 'CATEGORIES', migration: 'MIGRATIONS', outcome: 'STAGE_OUTCOMES' })[name]
      || (name === 'kind' ? parent?.properties?.category && parent?.properties?.id ? 'STATE_KINDS'
        : parent?.properties?.id && Object.keys(parent.properties).length === 2 ? 'PRINCIPAL_KINDS' : undefined : undefined)
      || (name === 'cardinality' && path.includes('fields') ? 'CARDINALITIES' : undefined)
    if (constant && !path.includes('ops') && !path.includes('ops_template')) assert.deepEqual(node.enum?.toSorted(), sets[constant], path.join('.'))
    for (const [name, value] of Object.entries(node.properties || {})) {
      const report = node['x-work-command-variants']?.report
      const property = name === 'outcome' && report ? report.oneOf[1].properties.outcome : value
      enums(property, [...path, name], node)
    }
    for (const name of ['items', 'additionalProperties']) if (typeof node[name] === 'object') enums(node[name], path, parent)
    for (const name of ['anyOf', 'oneOf', 'allOf']) for (const branch of node[name] || []) enums(branch, path, parent)
  }
  for (const [name, schema] of Object.entries(methods)) enums(schema, [name])
  const rollup = await readFile(resolve(root, 'src/domain/rollup.lua'), 'utf8')
  const functions = [...rollup.match(/local FUNCTIONS = \{([^}]+)\}/)[1].matchAll(/\b(\w+) = true/g)].map(match => match[1]).sort()
  for (const name of ['create', 'plan_schema', 'apply_schema']) {
    assert.deepEqual(methods[name].properties.declaration.anyOf[0].properties.fields.anyOf[0].items.properties.fn.enum.toSorted(), functions)
  }
})

test('a concurrent PostgreSQL harness cannot delete an active SQLite database or enter the runtime', async () => {
  const cache = resolve(root, 'test/.wippy')
  await mkdir(cache, { recursive: true })
  const directory = await mkdtemp(resolve(cache, 'harness-exclusion-'))
  const runner = resolve(directory, 'run.sh'), fake = resolve(directory, 'wippy')
  await writeFile(runner, await readFile(resolve(root, 'test/run.sh')))
  await writeFile(fake, `#!/usr/bin/env bash
set -e
printf '%s\n' "$WORK_HARNESS_ROLE" >> entered
if [ "$WORK_HARNESS_ROLE" = first ]; then
  printf 'owned\n' > .wippy/work-test.sqlite
  printf 'READY\n'
  while [ ! -e release ]; do sleep 0.01; done
fi
printf 'PASSED\n'
`, { mode: 0o755 })
  const first = spawn('bash', [runner], { env: { ...process.env, WIPPY: fake, WORK_HARNESS_ROLE: 'first' }, cwd: directory })
  const firstExit = once(first, 'close')
  try {
    await new Promise((accept, reject) => {
      first.once('error', reject)
      first.stdout.on('data', chunk => { if (chunk.toString().includes('READY')) accept() })
    })
    const second = spawn('bash', [runner, '--profile', 'postgres'], { env: { ...process.env, WIPPY: fake, WORK_HARNESS_ROLE: 'second' }, cwd: directory })
    const [code] = await once(second, 'close')
    assert.notEqual(code, 0, 'the conflicting run is refused')
    assert.equal(await readFile(resolve(directory, '.wippy/work-test.sqlite'), 'utf8'), 'owned\n')
    assert.equal(await readFile(resolve(directory, 'entered'), 'utf8'), 'first\n')
  } finally {
    await writeFile(resolve(directory, 'release'), '')
    assert.equal((await firstExit)[0], 0)
    await rm(directory, { recursive: true })
  }
})

test('every Work migration is bound to the host database', async () => {
  const { parseYamlDocuments } = await import(rulesPath)
  const [migrations, module] = await parseYamlDocuments(await Promise.all([
    readFile(resolve(root, 'src/migrations/_index.yaml'), 'utf8'),
    readFile(resolve(root, 'src/_index.yaml'), 'utf8'),
  ]))
  const database = module.entries.find(entry => entry.name === 'target_db')
  const bound = new Set(database.targets.filter(target => target.path === '.meta.target_db').map(target => target.entry))
  const missing = migrations.entries.filter(entry => entry.meta?.type === 'migration')
    .map(entry => `${migrations.namespace}:${entry.name}`).filter(id => !bound.has(id))
  assert.deepEqual(missing, [])
})

test('production libraries omit the old test-only exports', async () => {
  for (const [path, name] of [['command/items.lua', 'operation_names'], ['persist/generated.lua', 'delete_rows']]) {
    const source = await readFile(resolve(root, 'src', path), 'utf8')
    assert.ok(!source.includes(`function M.${name}(`), `${path} exports ${name}`)
  }
})
