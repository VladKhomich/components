<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
<script setup lang="ts">
import { latestRequest } from '@kickside/ui-kit/latestRequest'
import { useEvents, useHostVisibilityRefresh, useProps } from '@wippy-fe/webcomponent-vue'
import Button from 'primevue/button'
import { ref, shallowRef, watch } from 'vue'
import { isAccessLoss, problem } from '../model'
import type { Schema } from '../types'
import { readSchema } from '../work'
import type { SprintsEvents, SprintsProps } from './protocol'
import RowsSkeleton from './RowsSkeleton.vue'
import SprintsPanel from './SprintsPanel.vue'

const props = useProps<SprintsProps>()
const emit = useEvents<SprintsEvents>()
const schema = shallowRef<Schema>()
const error = shallowRef<unknown>()
const panel = ref<InstanceType<typeof SprintsPanel>>()
const begin = latestRequest()

async function loadSchema() {
  const board = props.value.boardId
  const current = begin()
  error.value = undefined
  if (!board) {
    schema.value = undefined
    return
  }
  try {
    const result = await readSchema(board)
    if (current()) schema.value = result.compiled
  } catch (failed) {
    if (!current()) return
    error.value = failed
    if (isAccessLoss(failed)) unavailable(failed)
  }
}

function unavailable(failed: unknown) {
  emit('error', { message: problem(failed).message })
}

let mounted = false
useHostVisibilityRefresh(async () => {
  await loadSchema()
  if (mounted) await panel.value?.refresh()
  mounted = true
})
watch(() => props.value.boardId, (board, previous) => {
  if (board === previous) return
  schema.value = undefined
  void loadSchema()
})
</script>

<template>
  <div class="planning-panel">
    <div v-if="error" class="kx-notice error" role="alert">
      <span>{{ problem(error).message }}</span>
      <Button type="button" label="Retry" size="small" text @click="loadSchema" />
    </div>
    <RowsSkeleton v-else-if="!schema && props.boardId" label="Loading sprints…" />
    <SprintsPanel v-else-if="schema && props.boardId" ref="panel" :board="props.boardId" :can-write="props.canWrite === true"
      :schema="schema" :sequence="props.sequence" @open="itemId => emit('issue-open', { itemId })"
      @changed="seq => emit('board-changed', { seq })" @denied="unavailable" />
  </div>
</template>
