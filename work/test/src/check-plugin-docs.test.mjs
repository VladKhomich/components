// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'

import { checkPluginDocs } from '../../scripts/check-plugin-docs.mjs'
const root = mkdtempSync(fileURLToPath(new URL('../.plugin-docs-test-', import.meta.url)))
try {
  const example = 'test/plugins/example-shelf'
  const source = `${example}/src/_index.yaml`
  const packageFile = `${example}/wippy.yaml`
  mkdirSync(join(root, example, 'src'), { recursive: true })
  mkdirSync(join(root, 'docs'))
  const sourceText = 'namespace: example.shelf\n'
  const packageText = 'module: shelf\n'
  writeFileSync(join(root, source), sourceText)
  writeFileSync(join(root, packageFile), packageText)
  const doc = join(root, 'docs/PLUGINS.md')
  const fence = (file, text) => `<!-- source: ${file} -->\n\`\`\`yaml\n${text}\`\`\`\n`

  const examples = fence(packageFile, packageText) + '\n' + fence(source, sourceText)
  writeFileSync(doc, examples)
  assert.deepEqual(checkPluginDocs(root), { problems: [], matched: 2 })
  const cli = fileURLToPath(new URL('../../scripts/check-plugin-docs.mjs', import.meta.url))
  const result = spawnSync(process.execPath, [cli, root], { encoding: 'utf8' })
  assert.ifError(result.error)
  assert.equal(result.status, 0, result.stderr)
  assert.equal(result.stdout.trim(), 'Matched 2 plugin documentation blocks')

  writeFileSync(doc, examples.replace('namespace:', 'name:'))
  assert.match(checkPluginDocs(root).problems.join('\n'), /differs.*_index\.yaml/)

  writeFileSync(doc, examples + '\n```lua\nreturn {}\n```\n')
  assert.match(checkPluginDocs(root).problems.join('\n'), /source marker/)

  writeFileSync(doc, fence(packageFile, packageText))
  assert.match(checkPluginDocs(root).problems.join('\n'), /Missing.*_index\.yaml/)
} finally {
  rmSync(root, { recursive: true, force: true })
}
