// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import {readFileSync} from 'node:fs'
import {expect, it} from 'vitest'

it('declares the view base path relative to the server root of its static mount', () => {
  const index = readFileSync('../src/_index.yaml', 'utf8')
  const basePath = index.match(/^ {4}base_path: (.+)$/m)?.[1]
  const staticPath = index.match(/^- name: ui_static\n(?: .*\n)*? {2}path: (.+)$/m)?.[1]
  expect(basePath).toBe('kickside-agent-onboarding')
  expect(staticPath).toBe(`/${basePath}`)
})
