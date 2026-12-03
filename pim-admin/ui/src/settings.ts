// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { WippyVueElement, define, lazyVueConfig } from '@wippy-fe/webcomponent-vue'
import type { WippyElementConfig, WippyPropsSchema } from '@wippy-fe/webcomponent-vue'
import stylesText from './styles.css?inline'
import type { CatalogSettingsEvents } from './types'

interface Props { catalogId?: string; embedded?: boolean; focusBack?: boolean; route?: string }
const propsSchema = { type: 'object', properties: { 'catalog-id': { type: 'string', default: '' }, embedded: { type: 'boolean', default: false }, route: { type: 'string' }, 'focus-back': { type: 'boolean', default: false } } } as WippyPropsSchema

class CatalogSettingsElement extends WippyVueElement<Props, CatalogSettingsEvents> {
  static get wippyConfig(): WippyElementConfig<Props> {
    return { propsSchema, hostCssKeys: ['themeConfigUrl', 'primeVueCssUrl'] as const, inlineCss: stylesText }
  }
  static get vueConfig() {
    return lazyVueConfig(() => import('./app/settings-config').then(module => module.config), { surface: 'page', loading: 'Loading catalog settings…', failed: 'Could not load the catalog settings. Reload the page to try again.', timeout: 30000 })
  }
}
export async function webComponent() { return CatalogSettingsElement }
define(import.meta.url, CatalogSettingsElement)
