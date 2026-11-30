// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { define } from '@wippy-fe/webcomponent-vue'
import { element } from './element'

const WorkDefaultsElement = element<Record<string, never>, Record<string, never>>(() => import('./app/defaults-config').then(module => module.config),
  { type: 'object', properties: {} })
export async function webComponent() { return WorkDefaultsElement }
define(import.meta.url, WorkDefaultsElement)
