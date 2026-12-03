// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { WippyVueElement, define, lazyVueConfig } from '@wippy-fe/webcomponent-vue'
import type { WippyElementConfig, WippyPropsSchema } from '@wippy-fe/webcomponent-vue'
import stylesText from './styles.css?inline'

type AdminProps = { route?: string }
type AdminEvents = { navigate: { route: string } | { path: string }; 'dirty-change': { dirty: boolean } }
const propsSchema: WippyPropsSchema = { type: 'object', properties: { route: { type: 'string', default: '' } } }

class MailAdminElement extends WippyVueElement<AdminProps, AdminEvents> {
  static get wippyConfig(): WippyElementConfig<AdminProps> {
    return { propsSchema, hostCssKeys: ['themeConfigUrl', 'primeVueCssUrl', 'iframeCssUrl'] as const, inlineCss: stylesText }
  }
  static get vueConfig() {
    return lazyVueConfig(() => import('./app/mount').then(module => module.config), { surface: 'page', loading: 'Loading…', failed: 'Could not load Mail administration. Reload the page to try again.', timeout: 30000 })
  }
}
export async function webComponent() { return MailAdminElement }
define(import.meta.url, MailAdminElement)
