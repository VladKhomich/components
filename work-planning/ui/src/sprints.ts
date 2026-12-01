// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { define } from '@wippy-fe/webcomponent-vue'
import { element } from './element'
import type { SprintsEvents, SprintsProps } from './sprints/protocol'

const SprintsElement = element<SprintsProps, SprintsEvents>(() => import('./sprints/mount').then(module => module.config), {
  type: 'object',
  properties: { 'board-id': { type: 'string' }, 'can-write': { type: 'boolean', default: false }, sequence: { type: 'integer' } },
})
export async function webComponent() { return SprintsElement }
define(import.meta.url, SprintsElement)
