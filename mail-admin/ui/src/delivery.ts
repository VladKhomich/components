// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { WippyVueElement, define, lazyVueConfig } from '@wippy-fe/webcomponent-vue'
import type { WippyElementConfig, WippyPropsSchema } from '@wippy-fe/webcomponent-vue'
import stylesText from './styles.css?inline'

type DeliveryProps = { config?: Record<string, unknown> }
type DeliveryEvents = { navigate: { path: string } }
const propsSchema: WippyPropsSchema = { type: 'object', properties: { config: { type: 'object' } } }

class DeliveryElement extends WippyVueElement<DeliveryProps, DeliveryEvents> {
  static get wippyConfig(): WippyElementConfig<DeliveryProps> {
    return { propsSchema, hostCssKeys: ['themeConfigUrl', 'primeVueCssUrl', 'iframeCssUrl'] as const, inlineCss: stylesText }
  }
  static get vueConfig() {
    return lazyVueConfig(() => import('./delivery/mount').then(module => module.config), { surface: 'compact', loading: 'Loading mail delivery settings…', failed: 'Could not load the mail delivery settings. Reload the page to try again.', delay: 200, timeout: 30000 })
  }
}
export async function webComponent() { return DeliveryElement }
define(import.meta.url, DeliveryElement)
