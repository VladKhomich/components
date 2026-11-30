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

export interface Field { code: string; title?: string; form?: string }
export interface ItemType { id: string; title?: string; process?: string }
export interface State { id: string; name?: string; category?: string }
export interface Process { id: string; states: State[] }
export interface Schema { fields: Field[]; item_types: ItemType[]; processes: Process[] }
export interface BoardSchema { compiled: Schema }

export interface SprintPreview {
  snapshot: Record<string, unknown> & { members?: unknown }
  token: string
}

export interface Outcome {
  status: string
  rolled_back?: boolean
  findings?: { code?: string; field?: string }[]
}

export interface WriteResult {
  outcomes: Outcome[]
  applied: boolean
  seq?: number
  as_of?: number
}

export interface SprintTotal {
  value?: { item: string } | null
  count: number
  measures?: { points?: number | string }
}

export interface GroupPage {
  groups?: SprintTotal[]
  group_after?: string
}
