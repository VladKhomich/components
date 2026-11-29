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
const quote = value => "'" + value.replaceAll("'", "''") + "'"
const schema = value => quote(JSON.stringify(value))
const input = op => expand(definitions[op.method])
const output = op => expand(definitions[op.output])
const publicMethods = operations.filter(op => !op.capability && !op.sprints)
const sprintMethods = operations.filter(op => op.sprints)
const capabilityMethods = operations.filter(op => op.capability)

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
  for (const op of methods) result += `      ${op.method}: ${binding}:handle_${op.method}\n`
  return result
}

const index = 'src/_index.yaml'
const rootIndex = await readFile(resolve(root, index), 'utf8')
const start = '# BEGIN GENERATED CONTRACTS\n'
const end = '# END GENERATED CONTRACTS'
const from = rootIndex.indexOf(start) + start.length
const to = rootIndex.indexOf(end)
if (from < start.length || to < from) throw new Error('Missing Planning contract block in ' + index)
await write(index, rootIndex.slice(0, from) +
  contract('planning', publicMethods) + contract('sprints', sprintMethods) + contract('sprint_reference', capabilityMethods) + rootIndex.slice(to))

let transports = yaml(api) + `- name: api_router
  kind: ns.requirement
  meta: {value_kind: http.router, comment: Bind to the authenticated Work router.}
  targets:
`
for (const op of publicMethods) transports += `  - {entry: '${api}:${op.method}.endpoint', path: .meta.router}\n`

let contractHandlers = ''
for (const op of operations) {
  const usesEstimates = op.method === 'check_capacity' || op.method === 'workload'
  const security = op.storage ? `  security:\n    policies: [${namespace}.security:db_access, ${namespace}.security:db_config_read]\n` +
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
  const sprintTool = op.sprints ? `  meta:
    type: tool
    public: true
    title: ${quote(op.title)}
    llm_alias: ${op.tool}
    llm_description: ${quote(op.title)}
    mcp: {required_scopes: [${op.scope}]}
    input_schema: ${schema(input(op))}
    output_schema: ${schema(output(op))}
` : ''
  contractHandlers += `- name: handle_${op.method}
  kind: function.lua
${sprintTool}  source: file://contracts.lua
  method: ${op.method}
  modules: [json]
${imports}
${security}`
  if (op.tool && !op.sprints) {
    const result = output(op)
    result.properties.success = { type: 'boolean', const: true }
    result.required.push('success')
    transports += `- name: ${op.method}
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
  imports: {client: '${namespace}:client', work: 'kickside.work:types'}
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
    http_errors: kickside.contract:http_errors
- name: ${op.method}.endpoint
  kind: http.endpoint
  method: ${op.http}
  func: http_${op.method}
  path: /work/planning/${op.method}
`
  }
}

const contractIds = ['planning', 'planning_binding'].map(name => namespace + ':' + name)
const handlers = publicMethods.map(op => binding + ':handle_' + op.method)
const tools = publicMethods.map(op => api + ':' + op.method)
const endpoints = publicMethods.map(op => api + ':' + op.method + '.endpoint')
transports += `- name: contract_access
  kind: security.policy
  meta: {private: true}
  groups: []
  policy:
    resources: [${[...contractIds, ...handlers].map(quote).join(', ')}]
    actions: [registry.get, contract.get, contract.open, contract.call, funcs.call]
    effect: allow
- name: tool_access
  kind: security.policy
  meta: {private: true}
  groups: []
  policy:
    resources: [${tools.map(quote).join(', ')}]
    actions: [registry.get, registry.find, funcs.call]
    effect: allow
- name: endpoint_access
  kind: security.policy
  meta: {private: true}
  groups: []
  policy:
    resources: [${endpoints.map(quote).join(', ')}]
    actions: [access]
    effect: allow
`
transports += `- name: user_security_scope
  kind: ns.requirement
  meta: {value_kind: security.scope}
  default: kickside.security.groups:members
  targets:
  - {entry: '${api}:contract_access', path: '.groups +='}
  - {entry: '${api}:tool_access', path: '.groups +='}
  - {entry: '${api}:endpoint_access', path: '.groups +='}
`
await write('src/api/_index.yaml', transports)

const bindingIndex = 'src/binding/_index.yaml'
const bindings = await readFile(resolve(root, bindingIndex), 'utf8')
const bindingStart = '# BEGIN GENERATED CONTRACT HANDLERS\n'
const bindingEnd = '# END GENERATED CONTRACT HANDLERS'
const bindingFrom = bindings.indexOf(bindingStart) + bindingStart.length
const bindingTo = bindings.indexOf(bindingEnd)
if (bindingFrom < bindingStart.length || bindingTo < bindingFrom) throw new Error('Missing Planning handler block')
await write(bindingIndex, bindings.slice(0, bindingFrom) + contractHandlers + bindings.slice(bindingTo))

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
