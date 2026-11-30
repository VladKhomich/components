// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { readdirSync, readFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'

function* sourceFiles(root, directory) {
  for (const entry of readdirSync(resolve(root, directory), { withFileTypes: true })) {
    const path = directory + '/' + entry.name
    if (entry.isDirectory()) yield* sourceFiles(root, path)
    else if (entry.isFile()) yield path
  }
}

export function checkPluginDocs(root) {
  const example = 'test/plugins/example-shelf'
  const files = new Set([example + '/wippy.yaml', ...sourceFiles(root, example + '/src')])
  const seen = new Set()
  const problems = []
  const lines = readFileSync(resolve(root, 'docs/PLUGINS.md'), 'utf8').split('\n')

  for (let i = 0; i < lines.length; i++) {
    const fence = /^ {0,3}([\x60]{3,}|~{3,})/.exec(lines[i])?.[1]
    if (!fence) continue
    const line = i + 1
    const source = /^<!-- source: (\S+) -->$/.exec(lines[i - 1] ?? '')?.[1]
    const start = i + 1
    const closing = new RegExp('^ {0,3}' + fence + fence[0] + '*[\\t ]*$')
    while (++i < lines.length && !closing.test(lines[i])) {}
    if (i >= lines.length) {
      problems.push('Unclosed code block at PLUGINS.md:' + line)
      break
    }
    if (!files.has(source)) {
      problems.push('Code block at PLUGINS.md:' + line + ' needs a source marker naming an Example Shelf file')
      continue
    }
    if (seen.has(source)) problems.push('Duplicate code block for ' + source)
    seen.add(source)
    const actual = lines.slice(start, i).join('\n') + (i > start ? '\n' : '')
    if (actual !== readFileSync(resolve(root, source), 'utf8')) {
      problems.push('Code block at PLUGINS.md:' + line + ' differs from ' + source)
    }
  }

  for (const source of files) {
    if (!seen.has(source)) problems.push('Missing code block for ' + source)
  }
  return { problems, matched: seen.size }
}

if (process.argv[1] && pathToFileURL(resolve(process.argv[1])).href === import.meta.url) {
  const root = resolve(process.argv[2] ?? fileURLToPath(new URL('..', import.meta.url)))
  const { problems, matched } = checkPluginDocs(root)
  for (const problem of problems) console.error(problem)
  if (problems.length > 0) process.exitCode = 1
  else console.log(`Matched ${matched} plugin documentation blocks`)
}
