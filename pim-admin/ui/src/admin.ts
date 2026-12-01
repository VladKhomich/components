// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { define } from '@wippy-fe/webcomponent-vue'
import { element } from './element'
import type { ComponentProps } from './types'

// The System tab: catalog schema administration, mounted by the shell's
// settings page under kickside-pim-admin.
const KicksidePimAdminElement = element<ComponentProps, Record<string, never>>(() => import('./app/admin-config').then(module => module.config),
  { type: 'object', properties: { route: { type: 'string', default: '' } } })
export async function webComponent() { return KicksidePimAdminElement }
define(import.meta.url, KicksidePimAdminElement)
