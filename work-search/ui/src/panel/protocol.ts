// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
// Work's board panel slot protocol v1: props in, events out.
export type SearchProps = { boardId?: string; canWrite?: boolean; sequence?: number }
export type SearchEvents = {
  'issue-open': { itemId: string }
  error: { message: string }
}
