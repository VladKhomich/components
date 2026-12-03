// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { WippyVueElement, define, lazyVueConfig } from '@wippy-fe/webcomponent-vue'
import type { WippyElementConfig, WippyPropsSchema } from '@wippy-fe/webcomponent-vue'
import stylesText from './styles.css?inline'
import type { SprintsEvents, SprintsProps } from './sprints/protocol'

const propsSchema: WippyPropsSchema = {
  type: 'object',
  properties: { 'board-id': { type: 'string' }, 'can-write': { type: 'boolean', default: false }, sequence: { type: 'integer' } },
}

class SprintsElement extends WippyVueElement<SprintsProps, SprintsEvents> {
  static get wippyConfig(): WippyElementConfig<SprintsProps> {
    return { propsSchema, hostCssKeys: ['themeConfigUrl', 'primeVueCssUrl', 'iframeCssUrl'] as const, inlineCss: stylesText }
  }
  static get vueConfig() {
    return lazyVueConfig(() => import('./sprints/mount').then(module => module.config), { surface: 'compact', loading: 'Loading sprints…', failed: 'Could not load sprints. Reload the page to try again.', delay: 200, timeout: 30000 })
  }
}
export async function webComponent() { return SprintsElement }
define(import.meta.url, SprintsElement)
