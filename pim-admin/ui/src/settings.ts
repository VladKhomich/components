// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { define } from '@wippy-fe/webcomponent-vue'
import type { WippyPropsSchema } from '@wippy-fe/webcomponent-vue'
import { element } from './element'
import type { CatalogSettingsEvents } from './types'

interface Props { catalogId?: string; embedded?: boolean; focusBack?: boolean; route?: string }
const CatalogSettingsElement = element<Props, CatalogSettingsEvents>(() => import('./app/settings-config').then(module => module.config),
  { type: 'object', properties: { 'catalog-id': { type: 'string', default: '' }, embedded: { type: 'boolean', default: false }, route: { type: 'string' }, 'focus-back': { type: 'boolean', default: false } } } as WippyPropsSchema)
export async function webComponent() { return CatalogSettingsElement }
define(import.meta.url, CatalogSettingsElement)
