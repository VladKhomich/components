// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
// Work's board panel slot protocol v1: props in, events out.
export type SprintsProps = { boardId?: string; canWrite?: boolean; sequence?: number }
export type SprintsEvents = {
  'issue-open': { itemId: string }
  'board-changed': { seq?: number }
  error: { message: string }
}
