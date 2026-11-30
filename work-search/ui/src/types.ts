// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
export type Values = Record<string, unknown>

export interface Issue {
  id: string
  key: string
  type: string
  state: string | Record<string, string>
  values: Values
}

export interface ItemPage {
  items?: Issue[]
  after?: unknown
  incomplete?: boolean
  reindexing?: boolean
}

export interface Option { id: string; label?: string }
export interface Field { code: string; title?: string; options?: Option[] }
export interface ItemType { id: string; title?: string; process?: string }
export interface State { id: string; name?: string; category?: string }
export interface Process { id: string; states: State[] }
export interface Schema { fields: Field[]; item_types: ItemType[]; processes: Process[] }
export interface BoardSchema { compiled: Schema }

export interface SavedSearch {
  view_id: string
  title?: string
  status?: string
  view?: { type: string; group_by?: string; boards?: unknown }
}

export interface ViewPage {
  views?: SavedSearch[] | Record<string, never>
  after?: string
}

export interface Principal { kind: string; id: string }
