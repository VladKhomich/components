// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { define } from '@wippy-fe/webcomponent-vue'
import { element } from './element'
import type { SearchEvents, SearchProps } from './panel/protocol'

const SearchElement = element<SearchProps, SearchEvents>(() => import('./panel/mount').then(module => module.config), {
  type: 'object',
  properties: { 'board-id': { type: 'string' }, 'can-write': { type: 'boolean', default: false }, sequence: { type: 'integer' } },
})
export async function webComponent() { return SearchElement }
define(import.meta.url, SearchElement)
