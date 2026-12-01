// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { define } from '@wippy-fe/webcomponent-vue'
import { element } from './element'

type SettingsProps = { boardId?: string; focusBack?: boolean; route?: string; embedded?: boolean }
type SettingsEvents = { navigate: { route: string }; 'back-to-boards': Record<string, never>; 'dirty-change': { dirty: boolean } }

const KicksideWorkSettings = element<SettingsProps, SettingsEvents>(() => import('./app/settings-config').then(module => module.config), {
  type: 'object', properties: {
    'board-id': { type: 'string', default: '', description: 'Board to administer.' },
    'focus-back': { type: 'boolean', default: false, description: 'Focus the first rail action when opening settings from the board picker.' },
    route: { type: 'string', description: 'Section and selected row in System.' },
    embedded: { type: 'boolean', default: false, description: 'Fits in a System detail pane.' },
  },
})
export async function webComponent() { return KicksideWorkSettings }
define(import.meta.url, KicksideWorkSettings)
