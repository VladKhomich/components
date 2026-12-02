// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { checkDependencies, checkEndpoints, parseYamlDocuments, run } from '../../scripts/module-rules.mjs'
import { access, readFile, readdir, stat } from 'node:fs/promises'
import { dirname, extname, relative, resolve, sep } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..')
let failed = false

function report(message) {
  console.error(`check-module: ${message}`)
  failed = true
}

async function exists(path) {
  try { await access(path); return true } catch { return false }
}

async function walk(directory) {
  const out = []
  for (const item of await readdir(directory, { withFileTypes: true })) {
    if (item.isDirectory() && ['.git', '.wippy', '.local', 'node_modules'].includes(item.name)) continue
    const full = resolve(directory, item.name)
    if (item.isDirectory()) out.push(...await walk(full))
    else if (item.isFile()) out.push(full)
  }
  return out
}

// Work plugin data comes from describe. These registry reads serve host data and module configuration.
const registryReads = new Map([
  ['src/binding/write.lua', ['get(source)']],
  ['src/domain/policy.lua', ['get("kickside.work.settings:" .. key)']],
  ['src/jobs/pack.lua', ['get(id)']],
  ['src/persist/db.lua', ['get(CONFIG)']],
  ['src/plugins/packs.lua', ['get(id)', 'find({ [".kind"] = "registry.entry", ["meta.type"] = "kickside.work.pack" })']],
  ['src/plugins/ui_apps.lua', ['find(selector)']],
  ['src/read/views.lua', ['find({ [".kind"] = "registry.entry", ["meta.type"] = "kickside.work.ui.view", ["meta.id"] = id })']],
])
for (const file of (await walk(resolve(root, 'src'))).filter(path => path.endsWith('.lua'))) {
  const source = await readFile(file, 'utf8')
  const sourcePath = relative(root, file).split(sep).join('/')
  for (const [, call] of source.matchAll(/\bregistry\s*\.\s*((?:find|get)\s*\([^)]*\))/g)) {
    if (!registryReads.get(sourcePath)?.includes(call)) report(`${sourcePath} must discover Work plugin data through describe`)
  }
  if (/\bsecurity\s*\.\s*can\s*\(\s*["']registry\.get["']/.test(source)) report(`${sourcePath} must discover Work plugin data through describe`)
  if (/errors\.wrap\([^\n]*\bor\s+["']missing["']|error\(tostring\(err\)\)/.test(source)) report(`${relative(root, file)} loses a native error boundary`)
  if (/:\s*any\b/.test(source)) report(`${relative(root, file)} uses any`)
  if (!file.endsWith('/types.lua') && /^type\s/m.test(source)) report(`${relative(root, file)} declares types outside types.lua`)
}

const family = ['work', 'work-planning', 'work-time', 'work-search', 'work-kanban', 'work-admin', 'work-templates', 'work-agent-queue']
const hostScoped = new Set(['work-admin'])
// Hold and fault fixtures. Work has no public pause, sweep-at-instant or fault hook, and the runtime checks
// process.send against a process id, so these exact references stay until a public way exists.
const declaredFixtures = new Set([
  // Scope resolver fixture that holds a bulk job delegates to the installed resolver.
  'work/test/src/bulk_move.yaml: private platform reference: kickside.users.binding:scope_resolver_func',
  // Sync fixture that holds a stage install delegates to the installed sync method.
  'work/test/src/flow_binding.yaml: private platform reference: kickside.sync:sync_prepare_install',
  // Frozen-plan fixture reads the schema command the held install replays.
  'work/test/src/flow_binding.yaml: private Work reference: kickside.work.command:schema_commands',
  // Threads fixture holds rebuild jobs by their job type.
  'work/test/src/reindex_threads.lua: private Work reference: kickside.work.jobs:reindex',
  'work/test/src/reindex_threads.lua: private Work reference: kickside.work.jobs:recompute',
  'work/test/src/_index.yaml: wildcard allow policy: fixture_gate_registry',
  // Retention runs at a supplied instant.
  'work/test/src/retention_fleet.yaml: private Work reference: kickside.work.jobs:retention',
  // Realtime capture receives process.send, which the runtime checks against the target process id.
  'work/test/src/_index.yaml: wildcard allow policy: realtime_capture_events',
  'work-planning/test/src/_index.yaml: wildcard allow policy: realtime_notices',
  // Parked-migration case injects a fault into the migration command.
  'work-admin/test/.wippy.yaml: override of a private or production entry: kickside.work.command:migration:imports.component',
  'work-admin/test/.wippy.yaml: private Work reference: kickside.work.command:migration',
])
const usedFixtures = new Set()
function fixture(path, message, token) {
  const key = `${path}: ${message}: ${token}`
  if (!declaredFixtures.has(key)) return false
  usedFixtures.add(key)
  return true
}
const tableOwners = [...family.slice(1), 'work'].map(module => [`kickside_${module.replaceAll('-', '_')}_`, module])
const moduleTables = tableOwners.map(([prefix]) => `${prefix}\\w*`).join('|')
const table = `${moduleTables}|kickside_(?:job|event|component|thread|setting|retention|user|projection)\\w*|app_users?\\w*|wippy_\\w+`
const tableStart = '(?:"?\\w+"?\\s*\\.\\s*)?"?'
const writes = new RegExp(`\\b(?:insert\\s+(?:or\\s+\\w+\\s+)?into|replace\\s+into|update(?:\\s+or\\s+\\w+)?|delete\\s+from|truncate(?:\\s+table)?)\\s+${tableStart}(?:${table})\\b`, 'i')
const reads = new RegExp(`(?<!\\bdelete\\s+)\\b(?:from|join)\\s+${tableStart}(?<table>${table})\\b`, 'gi')
const privateWork = /\bkickside\.work(?:\.(?:planning|time|search|kanban|admin|templates|agent_queue))?\.(?:api|binding|command|jobs|persist|plugins|read):[\w.-]*/g
const retentionRepo = /:(?:retention_repo|attachment_repo|item_repo|request_repo|catalog_repo)$/
const workRetentionImports = new Map([
  ['work/test/src/retention_fleet.yaml', new Set(['kickside.work.persist:operation_repo', 'kickside.work.persist:receipt_repo'])],
  ['work/test/src/suites/_index.yaml', new Set(['kickside.work.persist:board_repo', 'kickside.work.persist:process_repo'])],
  ['work/test/src/bulk_move.yaml', new Set(['kickside.work.persist:operation_repo'])],
  ['work/test/src/hardening.yaml', new Set(['kickside.work.persist:receipt_repo'])],
  ['work/test/src/suites/declarations_1.yaml', new Set(['kickside.work.persist:comment_repo'])],
  ['work/test/src/suites/board_policy_limits.yaml', new Set(['kickside.work.persist:link_repo'])],
])
const publicJobLocator = /\bboard_job\([^,]+, "(kickside\.work\.jobs:(?:migrate|pack|plugins|process|rebalance|recompute))"\)/
const timeRetentionImports = new Set([
  'kickside.work.time.persist:db',
  'kickside.work.time.persist:worklog_repo',
  'kickside.work.time.jobs:sweep',
])
const timeRetentionFixtures = new Set(['integration.yaml', 'lifecycle.yaml', 'worklogs_events.yaml']
  .map(file => `work-time/test/src/${file}`))
const privatePlatform = /\bkickside\.(?:core\.retention:prune|core\.retention\.service:runner|core\.lifecycle:(?:component_lifecycle_impl|consts)|core\.jobs:lease_release_listener|jobs\.lease_released|component:autoinit|security:trigger_reconcile|security\.binding:materialize_group_set|users\.binding:scope_resolver_func|users\.directory:(?:directory_lib|directory_groups)|sync:sync_prepare_install)\b/
const harnessRules = [
  ['SQL write into module or platform state', writes],
  ['backdating persisted state', new RegExp(`\\bupdate\\s+${tableStart}(?:${table})"?\\s+set\\s+[^;"\\r\\n]*\\b\\w+_at"?\\s*=`, 'i')],
  ['database trigger', /\bcreate\s+(?:or\s+replace\s+)?(?:constraint\s+)?trigger\b/i],
  ['private prune', /\bprune_thread\s*\(/],
  ['wall-clock wait', /\b(?:time\.sleep|pg_sleep)\s*\(|\btime\.after\(\s*[^)\n]*\)\s*:receive\(/],
  ['private platform reference', privatePlatform],
  ['forged event fixture', /\bcall\(\s*["'](?:app:)?trusted_append["']/],
  ['permissive actor factory', /\bactors\.make\s*\(/],
  ['override of a private or production entry', /^\s*["']?kickside\.[\w./-]+:[\w.-]+:(?!(?:contracts)["']?\s*:)\w[\w.]*["']?\s*:/m],
  ['either-or assertion', /\b(?:assert|test\.(?:ok|is_true))\([^\n]*?\b([\w.:[\]()]+)\s*==\s*(?:"[^"]*"|'[^']*'|[\w.]+)\s+or\s+\1\s*==/],
  ['conditional engine skip', /\bif[^\n]*(?:["'](?:postgres|sqlite)["']|sql\.type\.(?:POSTGRES|SQLITE))\s+then\s+return\s+end\b/],
]
const newline = /\r?\n/g
const registrySources = await Promise.all(family.map(async module => {
  const files = (await walk(resolve(root, '..', module, 'src'))).sort()
  const sources = await Promise.all(files.map(file => readFile(file, 'utf8')))
  return { module, files, sources }
}))
const productionLua = new Set(registrySources.flatMap(({ files, sources }) =>
  sources.filter((_, index) => files[index].endsWith('.lua'))))
for (const { module, files, sources } of registrySources) {
  const registries = await parseYamlDocuments(sources.filter((_, index) => /\.ya?ml$/.test(files[index])))
  const entries = registries.flatMap(registry => registry.entries ?? [])
  const declared = entries.filter(entry => entry.meta?.intent === 'module_access')
  // Security's members composition grants every module_access policy to all members, so a module whose
  // access the host assigns to a group of its choice names the policy and leaves the intent out.
  const policies = hostScoped.has(module) ? entries.filter(entry => entry.name === 'module_access') : declared
  if (hostScoped.has(module) && declared.length !== 0) {
    report(`${module}/src: host-scoped access declares no module_access intent while members composition ignores the host group`)
  }
  if (policies.length !== 1 || policies[0].kind !== 'security.policy' || policies[0].meta?.private
      || !Array.isArray(policies[0].groups) || policies[0].groups.length !== 0) {
    report(`${module}/src: I1 requires exactly one public security.policy with meta.intent: module_access and groups: []`)
  }

  const testRoot = resolve(root, '..', module, 'test')
  const namespace = 'kickside.' + module.replace('-', '.').replace('-', '_')
  const ownLayer = new RegExp(`^${namespace.replaceAll('.', '\\.')}\\.(?:api|binding|command|jobs|persist|plugins|read):`)
  const testFiles = (await walk(testRoot))
    .filter(file => /\.(lua|ya?ml|[cm]?js|ts|sh|sql)$/.test(file)).sort()
  const policyFiles = []
  let jobsWait = false
  for (const file of testFiles) {
    const path = `${module}/test/${relative(testRoot, file)}`
    const source = await readFile(file, 'utf8')
    if (/\.ya?ml$/.test(file) && source.includes('security.policy')) policyFiles.push({ path, source })
    const lua = file.endsWith('.lua')
    if (lua && productionLua.has(source)) report(`${path}: copied production Lua`)
    if (path.startsWith('work/test/plugins/')) continue
    if (/\/(?:round\d+|fire-)[^/]*\.(?:lua|ya?ml)$/.test(path)) report(`${path}: lane label in harness filename`)
    const polls = lua && /\btime\.ticker\s*\(|\btime\.after\(\s*["']\d+ms["']\s*\)\s*:receive\(/g
    const pollCount = polls ? [...source.matchAll(polls)].length : 0
    const boundedJobsWait = pollCount === 1 && !jobsWait && /\bjobs\.get_job(?:_statuses)?\s*\(/.test(source)
      && (/\btime\.after\(\s*["']\d+s["']/.test(source) || /\bfor\s+\w+\s*=\s*1,\s*\d+\s+do\b/.test(source))
    if (boundedJobsWait) jobsWait = true
    else if (pollCount) report(`${path}:${source.slice(0, source.search(polls)).split(newline).length}: polling outside one bounded public Jobs status wait`)
    const lines = source.split(newline)
    for (const [message, pattern] of harnessRules) {
      const matches = source.matchAll(new RegExp(pattern.source, pattern.flags + 'g'))
      for (const match of matches) {
        if (boundedJobsWait && message === 'wall-clock wait' && /^\btime\.after\(\s*["']\d+ms["']/.test(match[0])) continue
        const line = source.slice(0, match.index).split(newline).length
        const token = match[0].trim().replace(/^["']|["']?\s*:$/g, '')
        if (!/^\s*(?:--|#|\/\/)/.test(lines[line - 1]) && !fixture(path, message, token)) report(`${path}:${line}: ${message}`)
      }
    }
    // Engine unit tests live under test/src/unit and may import their own module's private entries.
    const unit = path.startsWith(`${module}/test/src/unit/`)
    for (const [index, line] of lines.entries()) {
      if (/^\s*(?:--|#|\/\/)/.test(line)) continue
      if ([...line.matchAll(privateWork)].some(([id]) => !/\.api:[\w.-]+\.endpoint$/.test(id)
        && !(unit && ownLayer.test(id))
        && !(id.startsWith(namespace + '.persist:') && retentionRepo.test(id))
        && !(module === 'work' && publicJobLocator.exec(line)?.[1] === id)
        && !workRetentionImports.get(path)?.has(id)
        && !(timeRetentionFixtures.has(path) && timeRetentionImports.has(id))
        && !fixture(path, 'private Work reference', id))) {
        report(`${path}:${index + 1}: private Work reference`)
      }
    }
    for (const match of source.matchAll(reads)) {
      const name = match.groups.table.toLowerCase()
      if (tableOwners.find(([prefix]) => name.startsWith(prefix))?.[1] === module) continue
      const line = source.slice(0, match.index).split(newline).length
      if (!/^\s*(?:--|#|\/\/)/.test(lines[line - 1])) report(`${path}:${line}: foreign table read`)
    }
  }

  const policiesByFile = await parseYamlDocuments(policyFiles.map(({ source }) => source))
  for (const [index, { path }] of policyFiles.entries()) {
    for (const entry of policiesByFile[index]?.entries ?? []) {
      if (entry.kind !== 'security.policy' || entry.policy?.effect !== 'allow') continue
      if ([entry.policy.resources].flat().some(resource => typeof resource === 'string' && resource.includes('*'))
          || [entry.policy.actions].flat().includes('*')) {
        if (!fixture(path, 'wildcard allow policy', entry.name)) report(`${path}:${entry.name}: wildcard allow policy`)
      }
      if ([entry.groups].flat().includes('wippy.security:process')) report(`${path}:${entry.name}: process group grant`)
    }
  }
}

for (const key of declaredFixtures) {
  const [path] = key.split(': ')
  if (!usedFixtures.has(key) && await exists(resolve(root, '..', path))) report(`${key}: declared fixture is no longer present`)
}

if (process.argv.includes('--conformance')) {
  if (failed) process.exit(1)
  console.log('Work family conformance checks passed')
  process.exit(0)
}

const identity = { organization: 'kickside', module: 'work', namespace: 'kickside.work' }
const yamlFiles = (await walk(resolve(root, 'src'))).filter(path => /\.ya?ml$/.test(path))
const documents = await parseYamlDocuments(await Promise.all([
  readFile(resolve(root, 'wippy.yaml'), 'utf8'),
  ...yamlFiles.map(file => readFile(file, 'utf8')),
]))
const [moduleManifest, ...registries] = documents
const rootIndex = registries[yamlFiles.indexOf(resolve(root, 'src/_index.yaml'))]
const securityIndex = registries[yamlFiles.indexOf(resolve(root, 'src/security/_index.yaml'))]
if (moduleManifest.organization !== identity.organization) report('manifest organization differs from module identity')
if (moduleManifest.module !== identity.module) report('manifest module differs from module identity')
if (Object.hasOwn(moduleManifest, 'version')) report('manifest must leave the release version to the publisher')
if (rootIndex.namespace !== identity.namespace) report('root namespace differs from module identity')
if (!securityIndex.entries.some(entry => entry.default === 'kickside.security.groups:members')) report('member scope must use the platform default')
for (const pattern of ['test/**', 'test:**', '.wippy/**', 'wippy.lock']) {
  if (!moduleManifest.exclude.includes(pattern)) report(`manifest must exclude ${pattern}`)
}
const runtime = process.env.WIPPY || 'wippy'
const namespaces = new Set(registries.map(registry => registry.namespace))
const installed = JSON.parse(await run(runtime, ['registry', 'list', '--ns', 'kickside.work*', '--json'], { cwd: resolve(root, 'test') }))
  .filter(entry => namespaces.has(entry.id.split(':', 1)[0]))
if (installed.filter(entry => entry.kind === 'ns.definition').length !== 1) report('module needs one root ns.definition')
if (!installed.some(entry => entry.id === 'kickside.work:types' && entry.kind === 'library.lua')) report('shared root types are missing')

const entries = []
// A process host requirement defaults to the application's process host; every other host resource is bound by the host.
const hostDefaults = new Set(['app:processes'])
for (let index = 0; index < registries.length; index += 1) {
  const registry = registries[index]
  const file = yamlFiles[index]
  for (const entry of registry.entries) {
    if (typeof entry.default === 'string' && /^app[:.]/.test(entry.default) && !hostDefaults.has(entry.default)) report(`${relative(root, file)}:${entry.name} selects a host-owned default`)
    entries.push({ ...entry, id: `${registry.namespace}:${entry.name}` })
  }
  for (const failure of checkDependencies(registry.entries)) report(`${relative(root, file)}:${failure}`)
}
for (const failure of checkEndpoints(entries, { namedHandlers: true })) report(failure)
const installedIds = new Map(installed.map(entry => [entry.id, entry.kind]))
for (const entry of entries) {
  if (installedIds.get(entry.id) !== entry.kind) report(`${entry.id} is missing or has a different kind in the installed registry; run make setup`)
}
const sourceIds = new Set(entries.map(entry => entry.id))
for (const entry of installed) {
  if (!sourceIds.has(entry.id)) report(`${entry.id} is absent from the source registry; run make setup`)
}

const markdownFiles = (await walk(root)).filter((path) => extname(path) === '.md')
for (const page of markdownFiles) {
  const markdown = await readFile(page, 'utf8')
  const sourceRelative = relative(root, page).split(sep).join('/')
  const lines = markdown.split('\n')
  let fenced = false
  for (let index = 0; index + 1 < lines.length; index += 1) {
    if (/^\s*(```|~~~)/.test(lines[index])) { fenced = !fenced; continue }
    if (!fenced && /^\s*\|.*\|\s*$/.test(lines[index])
        && /^\s*\|(?:\s*:?-{3,}:?\s*\|)+\s*$/.test(lines[index + 1])) {
      report(`${sourceRelative}:${index + 1} uses a pipe table unsupported by the Hub renderer`)
    }
  }
  for (const match of markdown.matchAll(/\[[^\]]*\]\(([^)]+)\)/g)) {
    const target = match[1].trim().replace(/^<|>$/g, '')
    if (!target || target.startsWith('#') || /^[a-z][a-z0-9+.-]*:/i.test(target)) continue
    const fileTarget = target.split('#', 1)[0]
    if (!fileTarget) continue
    const resolved = resolve(dirname(page), decodeURIComponent(fileTarget))
    if (!resolved.startsWith(`${root}${sep}`) || !await exists(resolved)) report(`${sourceRelative} has a broken local link: ${target}`)
  }
}

const allFiles = await walk(root)
const secretPatterns = [
  /\b(?:gh[oprsu]_[A-Za-z0-9]{20,}|glpat-[A-Za-z0-9_-]{20,}|wpy_[A-Za-z0-9_-]{20,})\b/,
  /-----BEGIN (?:RSA |OPENSSH |EC )?PRIVATE KEY-----/,
]
for (const file of allFiles) {
  const info = await stat(file)
  if (info.size > 4 * 1024 * 1024) continue
  const buffer = await readFile(file)
  if (buffer.includes(0)) continue
  const content = buffer.toString('utf8')
  if (secretPatterns.some((pattern) => pattern.test(content))) report(`${relative(root, file)} contains credential-like material`)
}


try {
  const tracked = (await run('git', ['ls-files'], {
    cwd: root,
    encoding: 'utf8',
    stdio: ['ignore', 'pipe', 'ignore'],
  })).trim().split('\n').filter(Boolean)
  for (const path of tracked) {
    if (path === 'wippy.lock' || path.startsWith('.wippy/') || path.includes('/node_modules/')
        || path.endsWith('.wapp') || path.endsWith('.env') || path.endsWith('.map')) {
      report(`generated or sensitive file is tracked: ${path}`)
    }
  }
} catch {
  // The repository may be checked before its first git init. All other checks still run.
}

if (failed) process.exit(1)
console.log(`Module checks passed for ${identity.organization}/${identity.module}: every endpoint resolves to a handler and every handler has exactly one endpoint (${entries.filter(entry => entry.kind === 'http.endpoint').length} endpoints)`)
