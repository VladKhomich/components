// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { expect, it } from 'vitest'
import { mount } from '@vue/test-utils'
import BuilderPlugins from './BuilderPlugins.vue'
import { createSchema, pluginFixture } from '../../test/fixtures'

const options = { types: [], scopes: [], plugins: [], checks: [], link_kinds: [], ui_apps: [], packs: [] }

it('shows a plugin admission problem without a configure action', async () => {
  const schema = createSchema()
  const plugin = {
    ...pluginFixture('app:stock'), active: true, installed: false,
    problem: { code: 'plugin_not_admitted', message: 'The deployment has not admitted this plugin.' },
  }
  schema.plugins = [plugin]
  const w = mount(BuilderPlugins, { props: { draft: { plugins: [{ use: plugin.plugin }] }, schema,
    options: { ...options, plugins: [plugin] } } })
  try {
    expect(w.get('.pim-plugin-state').text()).toBe('Not admitted')
    expect(w.get('[role="alert"]').text()).toContain('This deployment has not admitted this plugin.')
    await w.get('.kx-disclosure-toggle').trigger('click')
    expect(w.get('.pim-plugin-recovery').text()).toContain(plugin.problem.message)
    expect(w.get('.pim-plugin-recovery').text()).toContain('plugin_not_admitted')
    expect(w.findAll('button').some(button => button.text() === 'Configure')).toBe(false)
    expect(w.find('[role="switch"]').exists()).toBe(false)
  } finally { w.unmount() }
})

it('shows when an enabled plugin has a newer description', () => {
  const schema = createSchema()
  const plugin = { ...pluginFixture('app:stock'), title: 'Stock', active: true, lifecycle: { state: 'stale' as const } }
  schema.plugins = [plugin]
  const w = mount(BuilderPlugins, { props: { draft: { plugins: [{ use: plugin.plugin }] }, schema,
    options: { ...options, plugins: [plugin] } } })
  try {
    expect(w.get('.pim-plugin-state').text()).toBe('Update pending')
  } finally { w.unmount() }
})

it('groups plugins by purpose with enabled plugins first and states what each needs', () => {
  const schema = createSchema()
  const plugins = [
    { ...pluginFixture('app:search'), title: 'Search', category: 'Search', description: 'Find products by text.' },
    { ...pluginFixture('app:shelves'), title: 'Shelves', category: 'Inventory' },
    { ...pluginFixture('app:labels'), title: 'Labels', requires: ['app:search'] },
    { ...pluginFixture('app:stock'), title: 'Stock', category: 'Inventory' },
  ]
  schema.plugins = [{ ...plugins[3], active: true }]
  const w = mount(BuilderPlugins, { props: { draft: { plugins: [{ use: 'app:stock' }, { use: 'app:labels' }] }, schema,
    options: { ...options, plugins, scopes: [{ id: 'app:stock_filter', title: 'Stock levels', access: 'read', filters: {} }] } } })
  try {
    const groups = w.findAll('.kx-settings-group').map(group => [group.find('h2').text(), group.findAll('.kx-settings-item-title').map(title => title.text())])
    expect(groups).toEqual([['Inventory', ['Stock', 'Shelves']], ['Search', ['Search']], ['Other', ['Labels']], ['Product filters', ['Stock levels']]])
    const item = (title: string) => w.findAll('.kx-settings-item').find(row => row.get('.kx-settings-item-title').text() === title)!
    expect(item('Search').get('.kx-settings-item-desc').text()).toBe('Find products by text.')
    expect(item('Search').get('.kx-settings-item-meta').text()).toBe('Used by Labels')
    expect(item('Labels').get('.kx-settings-item-meta').text()).toBe('Needs Search')
    expect(item('Stock').get('.pim-plugin-state').text()).toBe('Enabled')
    expect(item('Labels').get('.pim-plugin-state').text()).toBe('Turns on when applied')
    expect(item('Shelves').get('.pim-plugin-state').text()).toBe('Available')
    for (const head of w.findAll('.kx-settings-item-head')) expect(head.text()).not.toMatch(/app:/)
  } finally { w.unmount() }
})
