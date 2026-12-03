// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { readFileSync, readdirSync } from 'node:fs'
import { expect, it, vi } from 'vitest'
import { parse } from 'yaml'
import { webComponent } from './admin'
import { webComponent as settingsComponent } from './settings'
import AdminRoot from './app/AdminRoot.vue'
import SettingsApp from './app/SettingsApp.vue'
import packageJson from '../package.json'

vi.mock('@wippy-fe/webcomponent-vue', () => ({
  WippyVueElement: class {},
  define: vi.fn(),
  lazyVueConfig: (lazyConfig: unknown, lazyUi: unknown) => ({ lazyConfig, mountLifecycle: true, lazyUi }),
}))

it('mounts exactly the admin and settings components on System with both host inputs', () => {
  const { entries } = parse(readFileSync('../src/_index.yaml', 'utf8'))
  const views = entries.filter((entry: { meta?: { type?: string } }) => entry.meta?.type === 'view.component')
  expect(views.map((entry: { name: string }) => entry.name).sort()).toEqual(['admin', 'catalog_settings'])
  for (const view of views) {
    expect(view.meta).toMatchObject({ announced: true, auto_register: true, base_path: 'kickside-pim-admin' })
    expect(readdirSync('../static')).toContain(view.meta.entry_point)
    expect(view.events).toHaveProperty('dirty-change', { type: 'object', properties: { dirty: { type: 'boolean' } }, required: ['dirty'] })
    expect(view.events).not.toHaveProperty('dirty-changed')
  }
  expect(views.find((view: { name: string }) => view.name === 'catalog_settings').props.properties).toMatchObject({ 'catalog-id': { type: 'string' }, embedded: { type: 'boolean' } })
  expect(entries.find((entry: { name: string }) => entry.name === 'settings_tab')).toMatchObject({ component_tag: 'kickside-pim-admin', access: 'kickside.pim.admin.api:defaults.endpoint' })
  expect(entries.some((entry: { meta?: { type?: string } }) => entry.meta?.type === 'ui.nav_item')).toBe(false)
})

it('publishes the runtime System route default and the registry description', async () => {
  const { entries } = parse(readFileSync('../src/_index.yaml', 'utf8'))
  const admin = entries.find((entry: { name: string }) => entry.name === 'admin')
  const { propsSchema } = (await webComponent()).wippyConfig
  const route = propsSchema?.properties?.route
  expect(route).toStrictEqual({ type: 'string', default: '' })
  expect(admin.props.properties.route).toStrictEqual({ ...route, description: expect.stringMatching(/\S/) })
  expect(packageJson.wippy.props.properties.route).toStrictEqual(admin.props.properties.route)
})

it('loads each root component and its plugins on first connect', async () => {
  for (const [load, root] of [[webComponent, AdminRoot], [settingsComponent, SettingsApp]] as const) {
    const { vueConfig } = await load()
    expect(vueConfig).not.toHaveProperty('rootComponent')
    expect(vueConfig.lazyUi).toMatchObject({ surface: 'page', loading: expect.stringMatching(/\S/), failed: expect.stringMatching(/\S/) })
    const config = await vueConfig.lazyConfig!()
    expect(config.rootComponent).toBe(root)
    expect(config.plugins).toHaveLength(1)
  }
})
