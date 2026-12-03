// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import type { Declaration } from './types'
import { clone, type SchemaPlan } from './app/settings/model'
export interface PackPlugin { plugin: string; installed: boolean; title?: string; config_schema?: Record<string, unknown>; problem?: { code: string; message: string } }
export interface AvailablePack { id: string; title: string; version: string; icon: string; description: string; requires: string[]; plugins: PackPlugin[] }
export interface UnavailablePack { id: string; title?: string; version?: string; icon?: string; description?: string; problem: { code: string; message: string } }
export type Pack = AvailablePack | UnavailablePack
export interface InstalledPack { id: string; title: string; description?: string; version?: string; requires: string[]; outdated?: boolean; canUpgrade?: boolean; upgradeReason?: string }
export const availablePack = (pack: Pack): pack is AvailablePack => !('problem' in pack)
export interface PackSelection { pack?: string; version?: string; starter?: boolean; plugin_configs?: Record<string, Record<string, unknown>> }
export interface PackRequest { pack: string; version?: string; expected_generation: number; maps?: Record<string, Record<string, string>>; plugin_configs?: Record<string, Record<string, unknown>>; resolutions?: Record<string, 'local' | 'incoming'> }
export interface PackPlan extends SchemaPlan {
  pack: string; version: string; digest: string; declaration: Declaration
  conflicts: { path: string; base: unknown; local_value: unknown; incoming: unknown }[]
  maps: Record<string, Record<string, string>>
  views?: { id: string; title: string }[]
  automations?: { id: string }[]
  traits?: string[]
  plugins?: string[]
}
export interface PackStatus { status: 'pending' | 'running' | 'done' | 'failed' | 'cancelled'; error_code?: string }
export interface PackResult extends PackStatus { operation_id: string; job_id: string; generation: number }

export function packChoice(pack: Pack) {
  const problem = availablePack(pack) ? pack.plugins.find(plugin => plugin.problem && plugin.installed)?.problem : pack.problem
  const unavailable = problem ? `${problem.message} (Error code: ${problem.code})`
    : availablePack(pack) && pack.plugins.some(plugin => !plugin.installed) ? 'A required plugin is unavailable.' : undefined
  return { ...pack, title: pack.title ?? 'Unnamed pack', icon: pack.icon ?? 'tabler:package-off', disabled: !!unavailable, unavailable }
}

export function upgradeRequest(pack: AvailablePack, generation: number): PackRequest {
  return { pack: pack.id, version: pack.version, expected_generation: generation }
}

export async function planUpgrade(input: PackRequest, plan: (request: PackRequest) => Promise<PackPlan>) {
  const request: PackRequest = { ...clone(input), resolutions: clone(input.resolutions ?? {}) }
  let response = await plan(request)
  if (!request.maps) { request.maps = clone(response.maps); response = await plan(request) }
  return { request, plan: response }
}
