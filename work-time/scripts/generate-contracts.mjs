// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { readFile, writeFile } from 'node:fs/promises'
import { resolve, dirname } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..')
const { definitions, operations, fixtures } = JSON.parse(
  await readFile(resolve(root, 'src/domain/vocabulary.json'), 'utf8'))
const namespace = 'kickside.work.time'
const api = namespace + '.api'
const binding = namespace + '.binding'
const traits = namespace + '.traits'
const security = namespace + '.security'
const quote = value => "'" + value.replaceAll("'", "''") + "'"
const schema = value => quote(JSON.stringify(value))
const input = op => expand(definitions[op.input ?? op.method])
const output = op => expand(definitions[op.output])
const routes = operations.filter(op => op.http)
const tools = operations.filter(op => op.tool)
const methods = operations.filter(op => op.output && op.method !== 'estimate_fields')
const storagePolicies = [security + ':db_config_access', security + ':db_access']
const endpoint = op => api + ':' + op.method + '.endpoint'
const resources = ids => ids.map(id => '    - ' + id).join('\n')
const index = ns => `# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
# Generated from src/domain/vocabulary.json.
version: '1.0'
namespace: ${ns}
entries:
`

function expand(value) {
  if (Array.isArray(value)) return value.map(expand)
  if (!value || typeof value !== 'object') return value
  if (value.$time_ref) {
    const definition = definitions[value.$time_ref]
    if (!definition) throw new Error('Unknown Time schema ' + value.$time_ref)
    return expand(definition)
  }
  return Object.fromEntries(Object.entries(value).map(([name, member]) => [name, expand(member)]))
}

async function write(path, content) {
  const target = resolve(root, path)
  if (process.argv.includes('--check')) {
    if (await readFile(target, 'utf8') !== content) throw new Error('Regenerate ' + path)
  } else {
    await writeFile(target, content)
  }
}

async function writeBlock(path, body) {
  const source = await readFile(resolve(root, path), 'utf8')
  const start = '# BEGIN generated from src/domain/vocabulary.json\n'
  const end = '# END generated\n'
  const first = source.indexOf(start)
  const last = source.indexOf(end)
  if (first < 0 || last < first) throw new Error('Missing generated block in ' + path)
  await write(path, source.slice(0, first) + start + body + end + source.slice(last + end.length))
}

function contractMethod(name, op) {
  return `  - name: ${name}
    description: ${quote(op.title)}
    input_schemas:
    - format: application/schema+json
      definition: ${schema(input(op))}
    output_schemas:
    - format: application/schema+json
      definition: ${schema(output(op))}
`
}

let contracts = `- name: api_router
  kind: ns.requirement
  meta: {value_kind: http.router, comment: The authenticated router used by Work.}
  targets:
${routes.map(op => `  - {entry: '${endpoint(op)}', path: .meta.router}`).join('\n')}
- name: time
  kind: contract.definition
  methods:
`
for (const op of methods) contracts += contractMethod(op.method, op)
contracts += `- name: time_binding
  kind: contract.binding
  contracts:
  - contract: ${namespace}:time
    default: true
    methods:
`
for (const op of methods) contracts += `      ${op.method}: ${binding}:handle_${op.method}\n`
contracts += '- name: estimate_fields\n  kind: contract.definition\n  methods:\n' +
  contractMethod('fields', operations.find(op => op.method === 'estimate_fields')) +
  `- name: estimate_fields_binding
  kind: contract.binding
  contracts:
  - contract: ${namespace}:estimate_fields
    default: true
    methods: {fields: ${binding}:handle_estimate_fields}
`
await writeBlock('src/_index.yaml', contracts)

let handlers = ''
for (const op of operations) {
  if (!op.output) continue
  const write = ['create', 'edit', 'delete'].includes(op.method)
  const policies = [...storagePolicies]
  if (write) policies.push(security + ':worklog_threads_call')
  if (['list', 'totals'].includes(op.method)) policies.push(security + ':secret_key_access')
  const groups = ['create', 'edit', 'totals', 'context'].includes(op.method)
    ? '    groups: [kickside.work.planning.security:sprint_reference_providers]\n' : ''
  const policy = ['context', 'estimate_fields'].includes(op.method) ? '' : `    policies: [${policies.join(', ')}]\n`
  handlers += `- name: handle_${op.method}
  kind: function.lua
  source: file://contracts.lua
  method: ${op.method}
  modules: [json]
  ${handlers ? 'imports: *handler_imports' : `imports: &handler_imports
    estimate: ${namespace}.domain:estimate
    schemas: ${namespace}.domain:schemas
    board: ${namespace}.read:board
    context: ${namespace}.read:context
    worklog: ${namespace}.command:worklog
    worklogs: ${namespace}.read:worklogs
    totals: ${namespace}.read:totals
    summary: ${namespace}.read:summary
    types: ${namespace}:types
    names: ${namespace}.read:names`}
${policy || groups ? '  security:\n' + policy + groups : ''}`
}
await writeBlock('src/binding/_index.yaml', handlers)

let transports = index(api) + `- name: csv
  kind: library.lua
  source: file://csv.lua
  imports: {types: '${namespace}:types'}
- name: request
  kind: library.lua
  source: file://request.lua
  modules: [http, json]
  imports:
    client: ${namespace}:client
    types: ${namespace}:types
    http_errors: kickside.contract:http_errors
`
for (const op of routes) {
  transports += `- name: http_${op.method}
  kind: function.lua
  source: file://handlers.lua
  method: ${op.method}
  modules: [http]
  ${op === routes[0] ? `imports: &http_imports
    request: ${api}:request
    csv: ${api}:csv
    client: ${namespace}:client` : 'imports: *http_imports'}
- name: ${op.method}.endpoint
  kind: http.endpoint
  method: ${op.http}
  func: http_${op.method}
  path: /work/boards/{board}/time/${op.path}
`
}
await write('src/api/_index.yaml', transports)

let toolEntries = index(traits)
for (const op of tools) {
  const result = output(op)
  result.properties.success = { type: 'boolean', const: true }
  result.required.push('success')
  toolEntries += `- name: ${op.entry}
  kind: function.lua
  meta:
    type: tool
    public: true
    title: ${quote(op.title)}
    llm_alias: ${op.tool}
    llm_description: ${quote(op.title)}
    mcp: {required_scopes: [state.${op.access}]}
    input_schema: ${schema(input(op))}
    output_schema: ${schema(result)}
  source: file://tools.lua
  method: ${op.method}
  imports: {client: '${namespace}:client', types: '${namespace}:types'}
`
}
await write('src/traits/_index.yaml', toolEntries)

const contractResources = [namespace + ':time', namespace + ':time_binding',
  ...methods.map(op => binding + ':handle_' + op.method)]
await writeBlock('src/security/_index.yaml', `- name: module_access
  kind: security.policy
  meta:
    title: Work Time
    surface: ${namespace}
    intent: module_access
    includes: [${['module_runtime', 'member_endpoints'].map(name => quote(security + ':' + name)).join(', ')}]
  groups: []
  policy:
    resources:
    - ${namespace}:plugin
    - ${namespace}:attachment
    - ${namespace}:attachment_manifest
    - ${namespace}:schema_provider
    - ${namespace}:logged_time
    - ${namespace}:estimate_fields
    - ${namespace}.events:worklog.changed
    - ${namespace}.events:time.over_estimate
    - ${namespace}.events:worklog_changed_port
    - ${namespace}.events:over_estimate_port
${resources(contractResources)}
    actions: [registry.get, registry.find]
    effect: allow
- name: module_runtime
  kind: security.policy
  meta: {private: true}
  groups: []
  policy:
    resources:
    - ${namespace}:schema_provider
    - ${binding}:resolve_schema
${resources(contractResources)}
    actions: [contract.get, contract.open, contract.call, contract.security, funcs.call, funcs.security]
    effect: allow
- name: member_endpoints
  kind: security.policy
  meta: {private: true}
  groups: []
  policy:
    resources:
${resources(routes.map(endpoint))}
    actions: [access]
    effect: allow
- name: tool_access
  kind: security.policy
  groups: []
  meta: { title: Work Time tools, surface: ${namespace}, intent: tool_access }
  policy:
    resources:
${resources(tools.map(op => traits + ':' + op.entry))}
    actions: [registry.get, registry.find, funcs.call]
    effect: allow
`)

function lua(data) {
  return 'assert(json.decode([==[' + JSON.stringify(data) + ']==]))'
}
const header = '-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0\n' +
  '-- Generated from src/domain/vocabulary.json.\nlocal json = require("json")\n'
const schemas = Object.fromEntries(operations.map(op => [op.method, {
  input: input(op), output: op.output ? output(op) : undefined,
  numeric: Object.entries(input(op).properties).filter(([, value]) => value.type === 'integer').map(([name]) => name),
}]))
await write('src/domain/schemas.lua', header + 'return ' + lua(schemas) + '\n')
await write('test/src/contracts_fixtures.lua', header + 'return ' + lua(fixtures) + '\n')
