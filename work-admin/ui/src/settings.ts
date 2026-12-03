// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { WippyVueElement, define, lazyVueConfig } from '@wippy-fe/webcomponent-vue'
import type { WippyElementConfig, WippyPropsSchema } from '@wippy-fe/webcomponent-vue'
import stylesText from './styles.css?inline'

type SettingsProps = { boardId?: string; focusBack?: boolean; route?: string; embedded?: boolean }
type SettingsEvents = { navigate: { route: string }; 'back-to-boards': Record<string, never>; 'dirty-change': { dirty: boolean } }
const propsSchema: WippyPropsSchema = {
  type: 'object', properties: {
    'board-id': { type: 'string', default: '', description: 'Board to administer.' },
    'focus-back': { type: 'boolean', default: false, description: 'Focus the first rail action when opening settings from the board picker.' },
    route: { type: 'string', description: 'Section and selected row in System.' },
    embedded: { type: 'boolean', default: false, description: 'Fits in a System detail pane.' },
  },
}

class KicksideWorkSettings extends WippyVueElement<SettingsProps, SettingsEvents> {
  static get wippyConfig(): WippyElementConfig<SettingsProps> {
    return { propsSchema, hostCssKeys: ['themeConfigUrl', 'primeVueCssUrl', 'iframeCssUrl'] as const, inlineCss: stylesText }
  }
  static get vueConfig() {
    return lazyVueConfig(() => import('./app/settings-config').then(module => module.config), { surface: 'page', loading: 'Loading board settings…', failed: 'Could not load the board settings. Reload the page to try again.', timeout: 30000 })
  }
}
export async function webComponent() { return KicksideWorkSettings }
define(import.meta.url, KicksideWorkSettings)
