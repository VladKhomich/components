// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { WippyVueElement, define, lazyVueConfig } from '@wippy-fe/webcomponent-vue'
import type { WippyElementConfig, WippyPropsSchema } from '@wippy-fe/webcomponent-vue'
import stylesText from './styles.css?inline'
import type { ComponentProps } from './types'

const propsSchema: WippyPropsSchema = { type: 'object', properties: { route: { type: 'string', default: '' } } }

// The System tab: catalog schema administration, mounted by the shell's
// settings page under kickside-pim-admin.
class KicksidePimAdminElement extends WippyVueElement<ComponentProps, Record<string, never>> {
  static get wippyConfig(): WippyElementConfig<ComponentProps> {
    return { propsSchema, hostCssKeys: ['themeConfigUrl', 'primeVueCssUrl'] as const, inlineCss: stylesText }
  }
  static get vueConfig() {
    return lazyVueConfig(() => import('./app/admin-config').then(module => module.config), { surface: 'page', loading: 'Loading…', failed: 'Could not load Catalogs administration. Reload the page to try again.', timeout: 30000 })
  }
}
export async function webComponent() { return KicksidePimAdminElement }
define(import.meta.url, KicksidePimAdminElement)
