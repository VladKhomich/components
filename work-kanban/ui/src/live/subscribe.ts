// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { on } from '@wippy-fe/proxy'
import type { createCoordinator } from './coordinator'

export function subscribeBoard(board: string, coordinator: ReturnType<typeof createCoordinator>) {
  const invalidate = () => coordinator.invalidate(undefined, true)
  const stopBoard = on('component.' + board, invalidate)
  const stopReconnect = on('@reconnect', invalidate)
  return () => {
    stopBoard()
    stopReconnect()
  }
}
