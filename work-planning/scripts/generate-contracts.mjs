// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { readFile, writeFile } from 'node:fs/promises'
import { dirname, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..')
const vocabulary = 'src/domain/vocabulary.json'
const { definitions, operations, fixtures } = JSON.parse(
  await readFile(resolve(root, vocabulary), 'utf8'))
const namespace = 'kickside.work.planning'
const api = namespace + '.api'
const domain = namespace + '.domain'
const binding = namespace + '.binding'
const traits = namespace + '.traits'
const security = namespace + '.security'
const quote = value => "'" + value.replaceAll("'", "''") + "'"
const schema = value => quote(JSON.stringify(value))
const input = op => expand(definitions[op.method])
const output = op => expand(definitions[op.output])
const publicMethods = operations.filter(op => !op.capability && !op.sprints)
const sprintMethods = operations.filter(op => op.sprints)
const capabilityMethods = operations.filter(op => op.capability)
const httpMethods = operations.filter(op => op.http)
const toolMethods = operations.filter(op => op.tool)
const routeId = op => api + ':' + op.method + '.endpoint'
const handlerId = op => binding + ':handle_' + op.method

function expand(value) {
  if (Array.isArray(value)) return value.map(expand)
  if (!value || typeof value !== 'object') return value
  if (value.$planning_ref) {
    const definition = definitions[value.$planning_ref]
    if (!definition) throw new Error('Unknown Planning schema ' + value.$planning_ref)
    return expand(definition)
  }
  return Object.fromEntries(Object.entries(value).map(([name, member]) => [name, expand(member)]))
}

function yaml(ns) {
  return '# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0\n' +
    `# Generated from ${vocabulary}.\nversion: '1.0'\nnamespace: ${ns}\nentries:\n`
}

async function write(path, content) {
  const target = resolve(root, path)
  if (process.argv.includes('--check')) {
    if (await readFile(target, 'utf8') !== content) throw new Error('Regenerate ' + path)
  } else {
    await writeFile(target, content)
  }
}

function contract(name, methods) {
  let result = `- name: ${name}
  kind: contract.definition
  methods:
`
  for (const op of methods) {
    result += `  - name: ${op.method}
    description: ${quote(op.title)}
    input_schemas:
    - format: application/schema+json
      definition: ${schema(input(op))}
    output_schemas:
    - format: application/schema+json
      definition: ${schema(output(op))}
`
  }
  result += `- name: ${name}_binding
  kind: contract.binding
  contracts:
  - contract: ${namespace}:${name}
    default: true
    methods:
`
  for (const op of methods) result += `      ${op.method}: ${handlerId(op)}\n`
  return result
}

async function writeBlock(path, section, generated) {
  const content = await readFile(resolve(root, path), 'utf8')
  const start = `# BEGIN GENERATED ${section}\n`
  const end = `# END GENERATED ${section}`
  const from = content.indexOf(start) + start.length
  const to = content.indexOf(end)
  if (from < start.length || to < from) throw new Error('Missing generated block in ' + path)
  await write(path, content.slice(0, from) + generated + content.slice(to))
}

const router = `- name: api_router
  kind: ns.requirement
  meta: {value_kind: http.router, comment: Bind to the authenticated Work router.}
  targets:
` + httpMethods.map(op => `  - {entry: ${quote(routeId(op))}, path: .meta.router}\n`).join('')
await writeBlock('src/_index.yaml', 'CONTRACTS AND ROUTER',
  router + contract('planning', publicMethods) + contract('sprints', sprintMethods) +
  contract('sprint_reference', capabilityMethods))

let contractHandlers = ''
for (const op of operations) {
  const usesEstimates = op.method === 'check_capacity' || op.method === 'workload'
  const policies = []
  if (op.storage) policies.push(`${namespace}.security:db_access`, `${namespace}.security:db_config_read`)
  if (['plan_close', 'close'].includes(op.method)) policies.push(`${namespace}.security:secret_key_access`)
  const security = policies.length ? `  security:\n    policies: [${policies.join(', ')}]\n` +
    (usesEstimates ? '    groups: [kickside.work.time.security:estimate_fields_providers]\n' : '') : ''
  const imports = contractHandlers ? '  imports: *contract_imports' : `  imports: &contract_imports
    close: ${namespace}.command:close
    close_reads: ${namespace}.read:close
    capacity: ${namespace}.command:capacity
    capacity_reads: ${namespace}.read:capacity
    edits: ${namespace}.command:membership
    reference: ${namespace}.read:sprint_reference
    schemas: ${domain}:schemas
    roadmap: ${namespace}.read:roadmap`
  contractHandlers += `- name: handle_${op.method}
  kind: function.lua
  source: file://contracts.lua
  method: ${op.method}
  modules: [json]
${imports}
${security}`
}
await writeBlock('src/binding/_index.yaml', 'CONTRACT HANDLERS', contractHandlers)

let transports = yaml(api) + `- name: request
  kind: library.lua
  source: file://request.lua
  modules: [http, json, registry]
  imports:
    http_errors: kickside.contract:http_errors
`
for (const op of httpMethods) {
  transports += `- name: http_${op.method}
  kind: function.lua
  source: file://handlers.lua
  method: ${op.method}
  imports: {request: '${api}:request', client: '${namespace}:client'}
- name: ${op.method}.endpoint
  kind: http.endpoint
  method: ${op.http}
  func: http_${op.method}
  path: /work/${op.sprints ? 'sprints' : 'planning'}/${op.method}
`
}
await write('src/api/_index.yaml', transports)

let tools = yaml(traits)
for (const op of toolMethods) {
  const result = output(op)
  result.properties.success = { type: 'boolean', const: true }
  result.required.push('success')
  tools += `- name: ${op.method}
  kind: function.lua
  meta:
    type: tool
    public: true
    title: ${quote(op.title)}
    llm_alias: ${op.tool}
    llm_description: ${quote(op.title)}
    mcp: {required_scopes: [${op.scope}]}
    input_schema: ${schema(input(op))}
    output_schema: ${schema(result)}
  source: file://tools.lua
  method: ${op.method}
  imports: {client: '${namespace}:client'}
`
}
await write('src/traits/_index.yaml', tools)

const contracts = ['planning', 'planning_binding', 'sprints', 'sprints_binding']
  .map(name => namespace + ':' + name)
const handlers = httpMethods.map(handlerId)
await writeBlock('src/security/_index.yaml', 'TRANSPORT ACCESS', `- name: module_access
  kind: security.policy
  meta:
    title: Work Planning
    surface: ${namespace}
    intent: module_access
    includes: [${['module_runtime', 'member_endpoints', 'member_ui'].map(name => quote(security + ':' + name)).join(', ')}]
  groups: []
  policy:
    resources:
    - ${namespace}:plugin
    - ${namespace}:attachment_manifest
    - ${namespace}:close_preparer
    - ${namespace}:attachment
    - ${namespace}:schema_provider
    - ${namespace}:sprints_panel
    - ${contracts.join('\n    - ')}
    - ${handlers.join('\n    - ')}
    actions: [registry.get, registry.find]
    effect: allow
- name: module_runtime
  kind: security.policy
  meta: {private: true}
  groups: []
  policy:
    resources:
    - ${namespace}:attachment
    - ${binding}:delete_attachment
    - ${namespace}:schema_provider
    - ${binding}:resolve_schema
    - ${contracts.join('\n    - ')}
    - ${handlers.join('\n    - ')}
    actions: [contract.get, contract.open, contract.call, contract.security, funcs.call, funcs.security]
    effect: allow
- name: member_endpoints
  kind: security.policy
  meta: {private: true}
  groups: []
  policy:
    resources:
    - ${httpMethods.map(routeId).join('\n    - ')}
    actions: [access]
    effect: allow
- name: member_ui
  kind: security.policy
  meta: {private: true}
  groups: []
  policy:
    resources:
    - ${namespace}:ui_static
    - ${namespace}:sprints_panel
    actions: [access]
    effect: allow
- name: tool_access
  kind: security.policy
  groups: []
  meta: { title: Work Planning tools, surface: ${namespace}, intent: tool_access }
  policy:
    resources:
    - ${toolMethods.map(op => traits + ':' + op.method).join('\n    - ')}
    actions: [registry.get, registry.find, funcs.call]
    effect: allow
`)

const header = '-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0\n' +
  `-- Generated from ${vocabulary}.\nlocal json = require("json")\n`
const lua = data => header + 'return assert(json.decode([==[' + JSON.stringify(data) + ']==]))\n'
const schemas = Object.fromEntries(operations.map(op => [op.method, { input: input(op), output: output(op) }]))
// Wippy contract calls can decode an empty array as an empty object.
for (const preview of [schemas.close.input, schemas.plan_close.output]) {
  const snapshot = preview.properties.snapshot.properties
  snapshot.members = { anyOf: [snapshot.members, { type: 'object', maxProperties: 0 }] }
}
await write('src/domain/schemas.lua', lua(schemas))
await write('test/src/contracts_fixtures.lua', lua(fixtures))
