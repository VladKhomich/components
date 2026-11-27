// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { readdirSync, readFileSync } from 'node:fs'
import { join, relative } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = process.argv[2] ?? fileURLToPath(new URL('../', import.meta.url))
const example = join(root, 'test/plugins/example-shelf')
const files = new Set(['wippy.yaml', ...readdirSync(join(example, 'src'), { recursive: true, withFileTypes: true })
  .filter(entry => entry.isFile())
  .map(entry => relative(example, join(entry.parentPath, entry.name)))])
const guide = readFileSync(join(root, 'docs/PLUGINS.md'), 'utf8')
const documented = new Set()
const problems = []

for (const marker of guide.matchAll(/^<!-- example: (\S+) -->\n/gm)) {
  const [, path] = marker
  const fence = /^```\w+\n([\s\S]*?)^```$/m.exec(guide.slice(marker.index + marker[0].length))
  if (!files.has(path) || documented.has(path)) {
    problems.push(`${path} must name an example file exactly once`)
    continue
  }
  documented.add(path)
  if (!fence || fence.index !== 0 || !Buffer.from(fence[1]).equals(readFileSync(join(example, path)))) {
    problems.push(`${path} differs from its block in docs/PLUGINS.md`)
  }
}

// Every shipped example file has a copyable block in the guide.
for (const path of files) {
  if (!documented.has(path)) problems.push(`${path} is missing from docs/PLUGINS.md`)
}

if (problems.length) {
  console.error(problems.join('\n'))
  process.exitCode = 1
} else {
  console.log(`Plugin guide matches ${documented.size} example files`)
}
