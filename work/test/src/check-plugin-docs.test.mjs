// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'

const checker = fileURLToPath(new URL('../../scripts/check-plugin-docs.mjs', import.meta.url))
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
  const check = () => spawnSync(process.execPath, [checker, root], { encoding: 'utf8' })

  const examples = fence(packageFile, packageText) + '\n' + fence(source, sourceText)
  writeFileSync(doc, examples)
  const clean = check()
  assert.equal(clean.status, 0, clean.stderr)

  writeFileSync(doc, examples.replace('namespace:', 'name:'))
  const drift = check()
  assert.equal(drift.status, 1, drift.stderr)
  assert.match(drift.stderr, /differs.*_index\.yaml/)

  writeFileSync(doc, examples + '\n```lua\nreturn {}\n```\n')
  const untracked = check()
  assert.equal(untracked.status, 1, untracked.stderr)
  assert.match(untracked.stderr, /source marker/)

  writeFileSync(doc, fence(packageFile, packageText))
  const missing = check()
  assert.equal(missing.status, 1, missing.stderr)
  assert.match(missing.stderr, /Missing.*_index\.yaml/)
} finally {
  rmSync(root, { recursive: true, force: true })
}
