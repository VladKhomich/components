// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { WippyVueElement, define, lazyVueConfig } from '@wippy-fe/webcomponent-vue'
import type { WippyElementConfig, WippyPropsSchema } from '@wippy-fe/webcomponent-vue'
import stylesText from './styles.css?inline'
import type { SearchEvents, SearchProps } from './panel/protocol'

const propsSchema: WippyPropsSchema = {
  type: 'object',
  properties: { 'board-id': { type: 'string' }, 'can-write': { type: 'boolean', default: false }, sequence: { type: 'integer' } },
}

class SearchElement extends WippyVueElement<SearchProps, SearchEvents> {
  static get wippyConfig(): WippyElementConfig<SearchProps> {
    return { propsSchema, hostCssKeys: ['themeConfigUrl', 'primeVueCssUrl', 'iframeCssUrl'] as const, inlineCss: stylesText }
  }
  static get vueConfig() {
    return lazyVueConfig(() => import('./panel/mount').then(module => module.config), { surface: 'compact', loading: 'Loading search…', failed: 'Could not load search. Reload the page to try again.', delay: 200, timeout: 30000 })
  }
}
export async function webComponent() { return SearchElement }
define(import.meta.url, SearchElement)
