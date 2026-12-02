// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { copyFileSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { dirname, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { after, before, test } from 'node:test'

const source = resolve(dirname(fileURLToPath(import.meta.url)), '../..')
const cache = resolve(source, 'work/test/.wippy')
const modules = ['work', 'work-planning', 'work-time', 'work-search', 'work-kanban', 'work-admin', 'work-templates', 'work-agent-queue']
const access = `- name: module_access
  kind: security.policy
  meta: {intent: module_access}
  groups: []
  policy: {resources: 'kickside.work:board', actions: registry.get, effect: allow}
`
const hostAccess = access.replace('meta: {intent: module_access}', 'meta: {title: Work Admin}')
let root

function write(path, content) {
  const target = resolve(root, path)
  mkdirSync(dirname(target), { recursive: true })
  writeFileSync(target, content)
}

function invoke(command, ...args) {
  const result = spawnSync(command, args, { cwd: root, encoding: 'utf8' })
  assert.ifError(result.error)
  return { status: result.status, output: result.stdout + result.stderr }
}

function conformance() {
  return invoke(process.execPath, 'work/scripts/check-module.mjs', '--conformance')
}

before(() => {
  mkdirSync(cache, { recursive: true })
  root = mkdtempSync(resolve(cache, 'conformance-'))
  for (const path of ['work/Makefile', 'work/scripts/check-module.mjs', 'scripts/check_structure.py', 'scripts/module-rules.mjs']) {
    mkdirSync(dirname(resolve(root, path)), { recursive: true })
    copyFileSync(resolve(source, path), resolve(root, path))
  }
  for (const module of modules) {
    const namespace = 'kickside.' + module.replace('-', '.').replace('-', '_')
    write(`${module}/src/_index.yaml`, `namespace: ${namespace}\nentries:\n- {name: definition, kind: ns.definition}\n`)
    write(`${module}/src/security/_index.yaml`, `namespace: ${namespace}.security\nentries:\n${module === 'work-admin' ? hostAccess : access}`)
    write(`${module}/test/src/case.lua`, '-- Public test case\n')
  }
  write('work-admin/ui/src/client.ts', 'export const board = "kickside.work:board"\n')
  write('work-kanban/ui/src/client.ts', 'export const board = "kickside.work:board"\n')
})

after(() => rmSync(root, { recursive: true, force: true }))

test('the structure checker rejects report-only mode', () => {
  const result = invoke('python3', '-B', 'scripts/check_structure.py', 'work', '--report-only')
  assert.equal(result.status, 2, result.output)
  assert.match(result.output, /unrecognized arguments: --report-only/)
})

test('the plugin ID gate covers Admin and Kanban UI source', () => {
  assert.equal(invoke('make', '-C', 'work', 'check-plugin-ids').status, 0)
  for (const module of ['work-admin', 'work-kanban']) {
    const path = `${module}/ui/src/plugin.ts`
    write(path, 'export const plugin = "kickside.work.planning:plugin"\n')
    try {
      const result = invoke('make', '-C', 'work', 'check-plugin-ids')
      assert.notEqual(result.status, 0)
      assert.match(result.output, new RegExp(`${module}/ui/src/plugin.ts:1`))
    } finally {
      rmSync(resolve(root, path))
    }
  }
})

test('I1 requires one public, ungrouped module_access policy in each Work module', () => {
  const clean = conformance()
  assert.equal(clean.status, 0, clean.output)
  const path = 'work-kanban/src/security/_index.yaml'
  const index = 'namespace: kickside.work.kanban.security\nentries:\n'
  try {
    for (const entries of [
      access.replace('intent: module_access', 'title: Work Kanban'),
      access + access.replace('name: module_access', 'name: other'),
      access.replace('groups: []', 'groups: [app:members]'),
      access.replace('kind: security.policy', 'kind: registry.entry'),
      access.replace('intent: module_access', 'intent: module_access, private: true'),
    ]) {
      write(path, index + entries)
      const result = conformance()
      assert.equal(result.status, 1, result.output)
      assert.match(result.output, /work-kanban.*I1.*module_access/)
    }
  } finally {
    write(path, index + access)
  }
})

test('a host-scoped module names its access policy and declares no intent', () => {
  const path = 'work-admin/src/security/_index.yaml'
  const index = 'namespace: kickside.work.admin.security\nentries:\n'
  try {
    for (const [entries, message] of [
      [access, /work-admin.*host-scoped access declares no module_access intent/],
      [hostAccess.replace('name: module_access', 'name: other'), /work-admin.*I1.*module_access/],
      [hostAccess.replace('groups: []', 'groups: [app:members]'), /work-admin.*I1.*module_access/],
    ]) {
      write(path, index + entries)
      const result = conformance()
      assert.equal(result.status, 1, result.output)
      assert.match(result.output, message)
    }
  } finally {
    write(path, index + hostAccess)
  }
})

test('a declared hold fixture passes only in its own file and is reported once it is gone', () => {
  const declared = 'work/test/src/retention_fleet.yaml'
  write(declared, "entries:\n- name: retention_at\n  owner: kickside.work.jobs:retention\n")
  try {
    const clean = conformance()
    assert.equal(clean.status, 0, clean.output)

    write('work/test/src/other.yaml', "owner: kickside.work.jobs:retention\n")
    const copied = conformance()
    assert.equal(copied.status, 1, copied.output)
    assert.ok(copied.output.includes('work/test/src/other.yaml:1: private Work reference'), copied.output)
    rmSync(resolve(root, 'work/test/src/other.yaml'))

    write(declared, 'entries: []\n')
    const stale = conformance()
    assert.equal(stale.status, 1, stale.output)
    assert.match(stale.output, /retention_fleet\.yaml: private Work reference: kickside\.work\.jobs:retention: declared fixture is no longer present/)
  } finally {
    rmSync(resolve(root, declared))
  }
})

test('the unit suite imports its own module privates and nothing else', () => {
  write('work/test/src/unit/fold.yaml', `namespace: app
entries:
- name: fold_test
  kind: function.lua
  imports: {fold: 'kickside.work.persist:board_fold', codec: 'kickside.work.persist:codec'}
`)
  write('work-time/test/src/unit/cursor.yaml', "imports: {cursor: 'kickside.work.time.read:cursor'}\n")
  const clean = conformance()
  assert.equal(clean.status, 0, clean.output)

  write('work/test/src/fold.yaml', "imports: {fold: 'kickside.work.persist:board_fold'}\n")
  write('work/test/src/unit/foreign.yaml', "imports: {rows: 'kickside.work.time.persist:worklog_repo'}\n")
  write('work-time/test/src/unit/host.yaml', "imports: {fold: 'kickside.work.persist:board_fold'}\n")
  write('work/test/src/unit/forged.lua', `db:execute("INSERT INTO kickside_work_item VALUES (?)")
funcs.call("app:trusted_append", event)
`)
  const dirty = conformance()
  assert.notEqual(dirty.status, 0)
  for (const location of [
    'work/test/src/fold.yaml:1: private Work reference',
    'work/test/src/unit/foreign.yaml:1: private Work reference',
    'work-time/test/src/unit/host.yaml:1: private Work reference',
    'work/test/src/unit/forged.lua:1: SQL write into module or platform state',
    'work/test/src/unit/forged.lua:2: forged event fixture',
  ]) assert.ok(dirty.output.includes(location), location + '\n' + dirty.output)
  rmSync(resolve(root, 'work/test/src/fold.yaml'))
  for (const module of ['work', 'work-time']) rmSync(resolve(root, module, 'test/src/unit'), { recursive: true })
})

test('the harness integrity gate reports source locations and permits public fixtures', () => {
  write('work/test/src/public.lua', `client.board():create(input)
threads:prune_boundary(input)
local notice = channel:subscribe()
local state = client.board():get(input)
test.is_true(writes[name] == true or covered[name] == true)
return state or notice:receive()
`)
  write('work/test/src/jobs_wait.lua', `for attempt = 1, 20 do
  if jobs.get_job(id).status == "done" then return end
  time.after("50ms"):receive()
end
`)
  write('work/test/.wippy.yaml', 'override:\n  app:db:kind: db.sql.postgres\n')
  write('work/test/src/public.yaml', `namespace: app
entries:
- name: fixture
  imports: {client: 'kickside.work:client', expiry: 'kickside.work.persist:retention_repo'}
  kind: library.lua
`)
  write('work-time/test/src/lifecycle.yaml', `namespace: app
entries:
- name: expiry
  kind: function.lua
  imports:
    db: kickside.work.time.persist:db
    rows: kickside.work.time.persist:worklog_repo
    retention: kickside.work.time.jobs:sweep
`)
  const clean = conformance()
  assert.equal(clean.status, 0, clean.output)

  write('work/src/real.lua', 'return { native = true }\n')
  write('work/test/src/copied.lua', 'return { native = true }\n')
  write('work-time/test/src/private.lua', 'funcs.call("kickside.work.time.jobs:retention")\n')
  write('work-time/test/src/private.yaml', "imports: {db: 'kickside.work.time.persist:db'}\n")
  write('work-search/test/src/case.lua', `db:execute("INSERT INTO kickside_work_7e223cc98f7a5065_item VALUES (?)")
db:execute("DELETE FROM kickside_event WHERE id = ?")
db:execute("UPDATE kickside_work_search_index SET created_at = ?")
db:query("SELECT * FROM kickside_work_7e223cc98f7a5065_set")
db:execute("CREATE TRIGGER hook AFTER UPDATE ON kickside_work_item BEGIN SELECT 1; END")
core.prune_thread(db, id, { cutoff = future })
time.sleep(1)
time.after(remaining):receive()
time.ticker("100ms")
funcs.call("kickside.work.jobs:owner")
funcs.call("kickside.security.binding:materialize_group_set")
fixture.call("trusted_append", facts)
actors.make(id)
test.is_true(state == "a" or state == "b")
if dialect ~= "postgres" then return end
funcs.call("kickside.work.jobs:" .. worker, args)
db:execute("INSERT INTO public.kickside_event VALUES (?)")
time.after("1s"):receive()
`)
  write('work-search/test/.wippy.yaml', 'profiles:\n  postgres:\n    override:\n      kickside.core:policy:meta.retention.events: 24h\n')
  write('work-search/test/src/private.yaml', `namespace: app
entries:
- name: fixture
  imports: {private: 'kickside.work.persist:fold_index'}
  kind: library.lua
- name: foreign_repository
  imports: {rows: 'kickside.work.persist:retention_repo'}
  kind: library.lua
- name: foreign_sweep
  imports: {retention: 'kickside.work.time.jobs:sweep'}
  kind: library.lua
- name: all
  kind: security.policy
  groups: [wippy.security:process]
  policy: {resources: '*', actions: '*', effect: allow}
`)
  const result = conformance()
  assert.equal(result.status, 1, result.output)
  assert.doesNotMatch(result.output, /work-search\/test\/src\/case.lua:2: foreign table read/)
  for (const diagnostic of [
    /work\/test\/src\/copied.lua.*copied production Lua/,
    /work-time\/test\/src\/private.lua:1.*private Work/,
    /work-time\/test\/src\/private.yaml:1.*private Work/,
    ...['SQL write', 'SQL write', 'backdating', 'foreign table', 'database trigger',
      'private prune', 'wall-clock wait', 'wall-clock wait', 'polling',
      'private Work', 'private platform', 'forged event', 'permissive actor', 'either-or assertion',
      'conditional engine skip', 'private Work', 'SQL write', 'wall-clock wait']
      .map((message, index) => new RegExp(`work-search/test/src/case.lua:${index + 1}.*${message}`)),
    /work-search\/test\/\.wippy.yaml:4.*override/,
    /work-search\/test\/src\/private.yaml:4.*private Work/,
    /work-search\/test\/src\/private.yaml:7.*private Work/,
    /work-search\/test\/src\/private.yaml:10.*private Work/,
    /work-search\/test\/src\/private.yaml.*wildcard allow/,
    /work-search\/test\/src\/private.yaml.*process group/,
  ]) assert.match(result.output, diagnostic)
})

test('describe gate rejects audited registry reads but permits host pack reads', () => {
  write('work/src/plugins/catalog.lua', 'local kind = registry.get(plugin.attachment)\n')
  write('work/src/command/plugin_lifecycle.lua', 'local kind = registry.get(row.impl_id)\n')
  write('work/src/plugins/packs.lua', 'local open = security.can("registry.get", binding)\nlocal pack = registry.get(id)\n')
  const result = conformance()
  assert.equal(result.status, 1, result.output)
  for (const path of ['plugins/catalog', 'command/plugin_lifecycle', 'plugins/packs']) {
    assert.match(result.output, new RegExp(`src/${path}.lua.*through describe`))
  }
  assert.equal((result.output.match(/src\/plugins\/packs.lua.*through describe/g) || []).length, 1)
})
