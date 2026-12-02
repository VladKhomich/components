// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { readFile, writeFile } from 'node:fs/promises'

const root = new URL('../', import.meta.url)
const { definitions, contracts, events, tools } = JSON.parse(await readFile(new URL('contract-sources/vocabulary.json', root), 'utf8'))
const check = process.argv.includes('--check')

function expand(value) {
  if (Array.isArray(value)) return value.map(expand)
  if (!value || typeof value !== 'object') return value
  if (value.$work_ref) {
    const { $work_ref, ...annotations } = value
    if (!( $work_ref in definitions)) throw new Error(`Unknown schema ${$work_ref}`)
    return { ...expand(definitions[$work_ref]), ...expand(annotations) }
  }
  return Object.fromEntries(Object.entries(value).map(([key, member]) => [key, expand(member)]))
}

async function output(path, render) {
  const file = new URL(path, root)
  const current = await readFile(file, 'utf8')
  const next = render(current)
  if (current === next) return
  if (check) throw new Error(`Regenerate ${path}`)
  await writeFile(file, next)
}

function block(source, section, render) {
  const begin = `# BEGIN generated ${section}\n`
  const end = `# END generated ${section}\n`
  const from = source.indexOf(begin) + begin.length
  const to = source.indexOf(end)
  if (from < begin.length || to < from) throw new Error(`Missing generated ${section} markers`)
  return source.slice(0, from) + render(source.slice(from, to)) + source.slice(to)
}

function quoted(schema) {
  return "'" + JSON.stringify(schema).replaceAll("'", "''") + "'"
}

await output('src/_index.yaml', source => block(source, 'contracts', () =>
  contracts.replace(/'({[^\n]+})'/g, (_, schema) => quoted(expand(JSON.parse(schema))))
    .replace(/@work_schema\(([^)]+)\)/g, (_, name) => JSON.stringify(expand(definitions[name])))))

await output('src/events/_index.yaml', source => block(source, 'events', () =>
  events.replace(/'({[^\n]+})'/g, (_, schema) => quoted(expand(JSON.parse(schema))))
    .replace(/@work_schema\(([^)]+)\)/g, (_, name) => JSON.stringify(expand(definitions[name])))))

await output('src/traits/_index.yaml', source => block(source, 'tools', content => {
  let index = 0
  const result = content.replace(/'({[^\n]+})'/g, () => {
    const { optional_board_id, tool_output, ...reference } = tools[index++]
    const schema = expand(reference)
    if (optional_board_id) schema.required = schema.required.filter(key => key !== 'board_id')
    if (tool_output) {
      schema.properties.success = expand(definitions.tool_success)
      schema.required = [...(schema.required ?? []), 'success']
    }
    return quoted(schema)
  })
  if (index !== tools.length) throw new Error('Tool schema slot count differs from vocabulary')
  return result
}))

function tolerant(schema) {
  if (!schema || typeof schema !== 'object') return schema
  if (Array.isArray(schema)) return schema.map(tolerant)
  if (!Object.keys(schema).length) return true
  const copy = Object.fromEntries(Object.entries(schema).map(([key, value]) => [key,
    ['properties', 'patternProperties', 'definitions', '$defs'].includes(key)
      ? Object.fromEntries(Object.entries(value).map(([name, node]) => [name, tolerant(node)]))
      : tolerant(value)]))
  if (copy.type === 'array' && !(copy.minItems > 0)) return { anyOf: [copy, { type: 'object', maxProperties: 0 }] }
  if (copy.type === 'object' && !copy.required?.length && !(copy.minProperties > 0)) {
    return { anyOf: [copy, { type: 'array', maxItems: 0 }] }
  }
  return copy
}

await output('src/domain/schemas.lua', source => source.replace(/-- BEGIN SCHEMAS\n[^]*?-- END SCHEMAS/, () => {
  const slots = { config: 'templates_pinned', input: 'templates_action_input', list: 'templates_list',
    publish: 'templates_publish', instantiate: 'templates_instantiate' }
  return '-- BEGIN SCHEMAS\n' + Object.entries(slots).map(([slot, name]) =>
    `M.${slot} = assert(json.decode([==[${JSON.stringify(tolerant(expand(definitions[name])))}]==]))\n`).join('') + '-- END SCHEMAS'
}))
