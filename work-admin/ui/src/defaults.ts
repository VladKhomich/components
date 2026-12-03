// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { WippyVueElement, define, lazyVueConfig } from '@wippy-fe/webcomponent-vue'
import type { WippyElementConfig, WippyPropsSchema } from '@wippy-fe/webcomponent-vue'
import stylesText from './styles.css?inline'

const propsSchema: WippyPropsSchema = { type: 'object', properties: {} }

class WorkDefaultsElement extends WippyVueElement<Record<string, never>, Record<string, never>> {
  static get wippyConfig(): WippyElementConfig {
    return { propsSchema, hostCssKeys: ['themeConfigUrl', 'primeVueCssUrl', 'iframeCssUrl'] as const, inlineCss: stylesText }
  }
  static get vueConfig() {
    return lazyVueConfig(() => import('./app/defaults-config').then(module => module.config), { surface: 'compact', loading: 'Loading Work settings…', failed: 'Could not load the Work settings. Reload the page to try again.', delay: 200, timeout: 30000 })
  }
}
export async function webComponent() { return WorkDefaultsElement }
define(import.meta.url, WorkDefaultsElement)
