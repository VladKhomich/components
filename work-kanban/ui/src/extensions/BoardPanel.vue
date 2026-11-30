<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
<script setup lang="ts">
import { loadByTagName } from '@wippy-fe/proxy'
import { ref, watch } from 'vue'
import type { BoardOption, WorkExtension } from '../work/types'

// A plugin's board panel, rendered through the slot protocol's props and events.
const props = defineProps<{ placement: WorkExtension, board: BoardOption, sequence?: number }>()
const emit = defineEmits<{ open: [id: string]; changed: [sequence?: number] }>()
const registered = ref<string>()
const loading = ref(false)
const failed = ref(false)

watch(() => props.placement.tag, async (value, _, cleanup) => {
  let current = true
  cleanup(() => { current = false })
  registered.value = undefined
  failed.value = false
  loading.value = !!value
  if (!value) return
  try {
    await loadByTagName(value)
    if (current) registered.value = value
  } catch {
    if (current) failed.value = true
  } finally {
    if (current) loading.value = false
  }
}, { immediate: true })

function open(event: CustomEvent<{ itemId?: unknown }>) {
  if (typeof event.detail?.itemId === 'string' && event.detail.itemId) emit('open', event.detail.itemId)
}
function changed(event: CustomEvent<{ seq?: unknown }>) {
  const seq = event.detail?.seq
  emit('changed', typeof seq === 'number' && Number.isSafeInteger(seq) && seq >= 0 ? seq : undefined)
}
</script>

<template>
  <component v-if="registered && !failed" :is="registered" class="kanban-board-panel" :board-id.attr="board.board_id"
    :can-write.attr="String(board.access.write)" :sequence.attr="sequence" @issue-open="open" @board-changed="changed" @error="failed = true" />
  <p v-else-if="loading" class="kanban-plugin-state" role="status">Loading {{ placement.title }}…</p>
  <p v-else class="kanban-plugin-state" role="status">{{ placement.title }} is temporarily unavailable.</p>
</template>
