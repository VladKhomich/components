// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { mkdir, readFile, writeFile } from 'node:fs/promises'
import { dirname, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..')
const vocabularyPath = 'contract-sources/vocabulary.json'
const vocabulary = JSON.parse(await readFile(resolve(root, vocabularyPath), 'utf8'))
const check = process.argv.includes('--check')

function expand(value) {
  if (Array.isArray(value)) return value.map(expand)
  if (!value || typeof value !== 'object') return value
  if (value.$work_ref) {
    const { $work_ref, ...annotations } = value
    const definition = vocabulary.definitions[$work_ref]
    if (!definition) throw new Error(`Unknown schema ${$work_ref}`)
    return { ...expand(definition), ...expand(annotations) }
  }
  return Object.fromEntries(Object.entries(value).map(([key, member]) => [key, expand(member)]))
}

const { operations, max_ops: maxOps } = vocabulary.operation_batch
if (!Array.isArray(operations) || !operations.length || new Set(operations).size !== operations.length ||
    operations.some(op => typeof op !== 'string' || !/^[a-z][a-z0-9_]*$/.test(op))) {
  throw new Error('Work operation_batch.operations must contain unique operation names')
}
if (!Number.isSafeInteger(maxOps) || maxOps < 1) {
  throw new Error('Work operation_batch.max_ops must be a positive integer')
}

function operationBatch(batch, allowed) {
  batch = expand(batch)
  batch.minItems = 1
  batch.maxItems = maxOps
  batch.items.properties.op = operationDiscriminator(allowed)
  batch.items.required = ['op']
  return batch
}

function operationDiscriminator(allowed) {
  return { type: 'string', enum: allowed, description: `Accepted: ${allowed.join(', ')}. Each operation returns its own outcome.` }
}

const definitions = vocabulary.definitions
definitions.apply_ops = operationBatch(definitions.apply_ops, operations)
definitions.bulk_ops = operationBatch(definitions.bulk_ops, operations.filter(op => op !== 'create'))
const preparedOps = expand(definitions.preparer_result.properties.ops)
delete preparedOps.items.properties.input
definitions.preparer_result.properties.ops = preparedOps
for (const op of ['transition', 'comment']) {
  if (!operations.includes(op)) throw new Error(`Unknown Work apply operation ${op}`)
  const schema = expand(definitions.apply_request)
  schema.properties.ops.items.properties.op = operationDiscriminator([op])
  definitions[`tool_${op}_input`] = schema
}

async function output(path, value) {
  const header = path.endsWith('.lua') ? '--' : '#'
  if (!value.startsWith(`${header} SPDX-License-Identifier:`)) {
    value = `${header} SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0\n${value}`
  }
  const filename = resolve(root, path)
  const current = await readFile(filename, 'utf8').catch(error => {
    if (error.code === 'ENOENT') return ''
    throw error
  })
  if (current === value) return
  if (check) throw new Error(`Regenerate contract schemas: ${path}`)
  await mkdir(dirname(filename), { recursive: true })
  await writeFile(filename, value)
}

async function updateBlock(path, label, render) {
  const source = await readFile(resolve(root, path), 'utf8')
  const begin = `# BEGIN generated ${label}\n`
  const end = `# END generated ${label}\n`
  const start = source.indexOf(begin)
  const from = start + begin.length
  const to = source.indexOf(end, from)
  if (start < 0 || to < 0) throw new Error(`Missing generated ${label} block: ${path}`)
  await output(path, source.slice(0, from) + render(source.slice(from, to)) + source.slice(to))
}

function adapterSchema(source) {
  const { optional_board_id, tool_output, ...reference } = source
  const schema = expand(reference)
  if (optional_board_id) {
    schema.required = schema.required.filter(key => key !== 'board_id')
  }
  if (tool_output) {
    schema.properties.success = expand({ $work_ref: 'tool_success' })
    schema.required = [...(schema.required ?? []), 'success']
  }
  return schema
}

function schemas(text, replacements) {
  let index = 0
  const result = text.replace(/'(\{[^\n]*\})'/g, () => {
    const value = replacements[index++]
    if (!value) throw new Error('Schema slot has no vocabulary entry')
    return `'${JSON.stringify(adapterSchema(value)).replaceAll("'", "''")}'`
  })
  if (index !== replacements.length) throw new Error('Schema slot count differs from the vocabulary')
  return result
}

for (const [path, template] of Object.entries(vocabulary.contracts)) {
  const text = template.replace(/'?@work_schema\(([^)]+)\)'?/g, (_, name) =>
    JSON.stringify(expand({ $work_ref: name }))).replace(/'(\{[^\n]*\})'/g, (_, raw) => {
    const parsed = JSON.parse(raw.replaceAll("''", "'"))
    return "'" + JSON.stringify(expand(parsed)).replaceAll("'", "''") + "'"
  })
  if (path === 'src/_index.yaml') {
    await updateBlock(path, 'contracts', () => text)
  } else {
    await output(path, text)
  }
}
for (const [path, replacements] of Object.entries(vocabulary.adapters)) {
  if (path === 'src/traits/_index.yaml') {
    await updateBlock(path, 'tools', text => schemas(text, replacements))
  } else {
    await output(path, schemas(await readFile(resolve(root, path), 'utf8'), replacements))
  }
}

await output('src/domain/operation_batch.lua', `-- Generated from ${vocabularyPath}.
local json = require("json")
return {
    operations = { ${operations.map(op => JSON.stringify(op)).join(', ')} },
    max_ops = ${maxOps},
    preparer_result = assert(json.decode([==[${JSON.stringify(expand(definitions.preparer_result))}]==])),
}
`)

// Compilation owns semantic validation; this shape checks declaration structure.
function structure(schema) {
  if (schema.anyOf?.[1]?.maxItems === 0) return structure(schema.anyOf[0])
  const result = {}
  for (const key of ['type', 'required', 'additionalProperties', 'maxProperties']) {
    if (schema[key] !== undefined) result[key] = schema[key]
  }
  if (schema.properties) result.properties = Object.fromEntries(
    Object.entries(schema.properties).map(([key, value]) => [key, structure(value)]))
  if (schema.items) result.items = structure(schema.items)
  if (schema.anyOf) result.anyOf = schema.anyOf.map(structure)
  return result
}
const declaration = structure(expand(vocabulary.declaration))
declaration.properties.processes.items = { type: 'object', properties: { id: { type: 'string' } }, required: ['id'] }
declaration.properties.policy = { type: 'object' }
const literal = JSON.stringify(declaration)
await output('src/domain/declaration_shape.lua', `local json = require("json")
local types = require("types")
local M = {}
local DATA = [==[${literal}]==]
function M.get(): (types.JsonObject?, error?)
    local value, err = json.decode(DATA)
    if err then return nil, err end
    return value :: types.JsonObject, nil
end
return M
`)

function luaSchema(name) {
  return `assert(json.decode([==[${JSON.stringify(expand({ $work_ref: name }))}]==]))`
}
async function updateLuaSchemas(path, schemas) {
  let source = await readFile(resolve(root, path), 'utf8').catch(error => {
    if (error.code === 'ENOENT') return null
    throw error
  })
  if (source === null) return
  for (const [name, definition] of Object.entries(schemas)) {
    const slot = new RegExp(`^local ${name} = .*$`, 'm')
    if (!slot.test(source)) throw new Error(`Missing schema slot ${name}: ${path}`)
    source = source.replace(slot, () => `local ${name} = ${definition}`)
  }
  await output(path, source)
}
await updateLuaSchemas('src/plugins/packs.lua', {
  VIEW_CREATE: `shape.tolerant(${luaSchema('view_create_request')} :: domain.JsonObject)`,
})

await updateLuaSchemas('src/read/feed.lua', {
  TOKEN_SCHEMA: `${luaSchema('plugin_feed_token')} :: work.JsonObject`,
})

await output('src/templates/schemas.lua', `local json = require("json")
local shape = require("shape")
local types = require("types")
return {
    config = shape.tolerant(${luaSchema('templates_pinned')} :: types.Map),
    input = shape.tolerant(${luaSchema('templates_action_input')} :: types.Map),
}
`)

await updateLuaSchemas('src/binding/wait.lua', {
  INPUT_SCHEMA: `shape.tolerant(${luaSchema('wait_for_item_input')} :: types.Map)`,
  CONFIG_SCHEMA: `shape.tolerant(${luaSchema('wait_for_item_config')} :: types.Map)`,
})
