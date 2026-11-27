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
const quote = value => "'" + value.replaceAll("'", "''") + "'"
const schema = value => quote(JSON.stringify(value))
const input = op => expand(definitions[op.input ?? op.method])
const output = op => expand(definitions[op.output])
const routes = operations.filter(op => op.http)
const tools = operations.filter(op => op.tool)
const methods = operations.filter(op => op.output && op.method !== 'estimate_fields')
const storagePolicies = [namespace + '.security:db_config_access', namespace + '.security:db_access']

function handlerPolicies(op) {
  const policies = op.sprint_report
    ? [...storagePolicies, namespace + '.worklogs:sprint_discovery']
    : storagePolicies
  return policies.join(', ')
}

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

let contracts = `- name: time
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

let transports = `- name: api_router
  kind: ns.requirement
  meta: {value_kind: http.router, comment: The authenticated router used by Work.}
  targets:
`
for (const op of routes) transports += `  - {entry: '${api}:${op.method}.endpoint', path: .meta.router}\n`
let handlers = ''
for (const op of operations) {
  if (!op.output) continue
  handlers += `- name: handle_${op.method}
  kind: function.lua
  source: file://contracts.lua
  method: ${op.method}
  modules: [funcs, json]
  ${handlers ? 'imports: *handler_imports' : `imports: &handler_imports
    estimate: ${namespace}.domain:estimate
    schemas: ${namespace}.domain:schemas
    items: ${namespace}.reads:items
    reports: ${namespace}.reads:reports
    snapshot: ${namespace}.reads:snapshot
    types: ${namespace}.reads:types
    time_types: ${namespace}:types
    names: ${namespace}.reads:names`}
  security:
    policies: [${handlerPolicies(op)}]
`
}
await writeBlock('src/binding/_index.yaml', handlers)
for (const op of operations) {
  if (op.tool) {
    const result = output(op)
    result.properties.success = { type: 'boolean', const: true }
    result.required.push('success')
    transports += `- name: ${op.entry}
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
  imports: {client: '${namespace}:client'}
`
  }
  if (op.http) {
    transports += `- name: http_${op.method}
  kind: function.lua
  source: file://http.lua
  method: ${op.method}
  modules: [http, json]
  imports:
    client: ${namespace}:client
    types: ${namespace}:types
    http_errors: kickside.contract:http_errors
    csv: ${api}:csv
- name: ${op.method}.endpoint
  kind: http.endpoint
  method: ${op.http}
  func: http_${op.method}
  path: /work/boards/{board}/time/${op.path}
`
  }
}
const contractResources = [namespace + ':time', namespace + ':time_binding', namespace + ':estimate_fields',
  namespace + ':estimate_fields_binding', ...operations.filter(op => op.output).map(op => binding + ':handle_' + op.method)]
transports += `- name: transport_access
  kind: security.policy
  meta: {private: true}
  groups: []
  policy:
    resources: [${[...contractResources, ...tools.map(op => api + ':' + op.entry)].map(quote).join(', ')}]
    actions: [registry.get, registry.find, contract.get, contract.open, contract.call, funcs.call]
    effect: allow
- name: endpoint_access
  kind: security.policy
  meta: {private: true}
  groups: []
  policy:
    resources: [${routes.map(op => quote(api + ':' + op.method + '.endpoint')).join(', ')}]
    actions: [access]
    effect: allow
`
await writeBlock('src/api/_index.yaml', transports)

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
