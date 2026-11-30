// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { shallowReactive, watch } from 'vue'
import type { Principal } from './types'
import { resolvePrincipals } from './work'

export function principal(value: unknown): Principal | undefined {
  if (value && typeof value === 'object' && 'kind' in value && 'id' in value
    && typeof value.kind === 'string' && typeof value.id === 'string') return { kind: value.kind, id: value.id }
}

function directoryRef(value: unknown) {
  const ref = typeof value === 'string' ? { kind: 'user', id: value } : principal(value)
  if (ref?.id && (ref.kind === 'user' || ref.kind === 'group')) return { type: ref.kind, id: ref.id }
}

// Display names for the people on the visible rows, resolved in batches of 50.
export function usePrincipalNames(values: () => unknown[]) {
  const labels = shallowReactive(new Map<string, string>())
  const key = (row: { type: string; id: string }) => row.type + ':' + row.id
  const pending = new Set<string>()
  watch(values, async current => {
    const refs = new Map<string, NonNullable<ReturnType<typeof directoryRef>>>()
    for (const value of current) {
      const ref = directoryRef(value)
      if (ref && !labels.has(key(ref)) && !pending.has(key(ref))) refs.set(key(ref), ref)
    }
    const ids = Array.from(refs.keys())
    for (const id of ids) pending.add(id)
    for (let offset = 0; offset < ids.length; offset += 50) {
      const batch = ids.slice(offset, offset + 50)
      try {
        for (const row of await resolvePrincipals(batch.map(id => refs.get(id)!))) {
          if (batch.includes(key(row)) && row.label && row.label !== row.id) labels.set(key(row), row.label)
        }
      } catch {
        // A missing name shows the person as unavailable; the search result still opens.
      } finally {
        for (const id of batch) pending.delete(id)
      }
    }
  }, { immediate: true })
  return (value: unknown) => {
    const ref = directoryRef(value)
    return ref ? labels.get(key(ref)) : undefined
  }
}
