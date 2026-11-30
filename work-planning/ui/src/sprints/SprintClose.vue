<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
<script setup lang="ts">
import { latestRequest } from '@kickside/ui-kit/latestRequest'
import Button from 'primevue/button'
import Dialog from 'primevue/dialog'
import Select from 'primevue/select'
import { computed, onScopeDispose, ref, shallowRef, useId, watch } from 'vue'
import { checkedWrite, KeyedWrite, memberCount, problem, title } from '../model'
import type { Issue, SprintPreview, WriteResult } from '../types'
import { commitClosure, previewClosure } from '../work'

const props = defineProps<{
  board: string; sprint: Issue; destinations: Issue[]; defaultDestination?: string; canWrite: boolean
}>()
const emit = defineEmits<{ close: []; changed: [sequence?: number] }>()
const id = useId()
const destination = ref(props.defaultDestination)
const preview = shallowRef<SprintPreview>()
const pending = ref(false)
const saving = ref(false)
const uncertain = ref(false)
const error = shallowRef<unknown>()
const begin = latestRequest()
const command = new KeyedWrite<Pick<SprintPreview, 'snapshot' | 'token'>, WriteResult>(body => commitClosure(body).then(checkedWrite))
const destinations = computed(() => [{ id: undefined, title: 'Backlog' }, ...props.destinations.filter(sprint => sprint.id !== props.sprint.id)
  .map(sprint => ({ id: sprint.id, title: title(sprint) }))])
const destinationName = computed(() => destinations.value.find(row => row.id === destination.value)?.title ?? 'Backlog')
const count = computed(() => memberCount(preview.value))
const failure = computed(() => problem(error.value))

async function plan() {
  if (!props.canWrite || saving.value || uncertain.value) return
  const current = begin()
  preview.value = undefined
  error.value = undefined
  pending.value = true
  try {
    const result = await previewClosure(props.board, props.sprint.id, destination.value)
    if (current()) preview.value = result
  } catch (failed) {
    if (current()) error.value = failed
  } finally {
    if (current()) pending.value = false
  }
}

async function closeSprint() {
  if (!props.canWrite || !preview.value || saving.value) return
  saving.value = true
  error.value = undefined
  const { snapshot, token } = preview.value
  try {
    const result = await command.submit({ snapshot, token })
    emit('changed', result.seq ?? result.as_of)
  } catch (failed) {
    error.value = failed
    if (problem(failed).code === 'planning_snapshot_stale') preview.value = undefined
  } finally {
    saving.value = false
    uncertain.value = command.uncertain
  }
}

watch(destination, plan, { immediate: true })
onScopeDispose(begin)
function close(visible: boolean) {
  if (!visible && !saving.value && !uncertain.value) emit('close')
}
</script>

<template>
  <Dialog visible modal :draggable="false" :closable="!saving && !uncertain" :close-on-escape="!saving && !uncertain"
    :aria-labelledby="id + '-heading'" :style="{ width: 'min(28rem, calc(100% - 1.5rem))' }" @update:visible="close">
    <template #header>
      <span :id="id + '-heading'" class="kx-modal-head-title">Close sprint</span>
    </template>
    <div class="planning-close">
      <p><strong dir="auto">{{ title(sprint) }}</strong> will close. Completed and canceled issues stay in this sprint.</p>
      <label :for="id + '-destination'">Move unfinished issues to</label>
      <Select v-model="destination" :input-id="id + '-destination'" :options="destinations" option-label="title" option-value="id"
        :disabled="saving || uncertain || !canWrite" fluid />
      <p v-if="pending" role="status">Preparing preview…</p>
      <p v-if="preview" class="kx-notice" role="status">
        {{ count }} unfinished {{ count === 1 ? 'issue' : 'issues' }} will move to {{ destinationName }}.
      </p>
      <div v-if="error" class="kx-notice error planning-failure" role="alert">
        <span>{{ failure.message }}</span>
        <small v-if="failure.code">{{ failure.code }}</small>
        <Button v-if="!preview && canWrite" type="button" text size="small" label="Preview again" @click="plan" />
      </div>
    </div>
    <template #footer>
      <Button label="Cancel" severity="secondary" outlined :disabled="saving || uncertain" @click="close(false)" />
      <Button :label="uncertain ? 'Retry closure' : 'Close sprint'" :disabled="!preview || !canWrite" :loading="saving" @click="closeSprint" />
    </template>
  </Dialog>
</template>
