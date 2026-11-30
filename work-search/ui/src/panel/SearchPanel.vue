<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
<script setup lang="ts">
import EmptyState from '@kickside/ui-kit/EmptyState.vue'
import Button from 'primevue/button'
import InputText from 'primevue/inputtext'
import Select from 'primevue/select'
import { computed, ref, useId, watch } from 'vue'
import { useCursorPage } from '../cursor'
import { problem, savedSearches, searchRequest } from '../model'
import type { SavedSearch, Schema } from '../types'
import { listViews, queryItems, runView } from '../work'
import RowsSkeleton from './RowsSkeleton.vue'
import SearchResults from './SearchResults.vue'

const props = defineProps<{ board: string; schema: Schema; sequence?: number }>()
const emit = defineEmits<{ open: [id: string]; denied: [problem: unknown] }>()
const id = useId()
const text = ref('')
const selection = ref<string>()
const denied = (failed: unknown) => emit('denied', failed)
const views = useCursorPage(async (after?: string) => {
  const page = await listViews(props.board, after)
  return { rows: savedSearches(page), after: page.after }
}, (row: SavedSearch) => row.view_id, denied)
const { rows: savedViews, error: viewsError, after: moreViews, pending: loadingViews } = views
const selected = computed(() => savedViews.value.find(row => row.view_id === selection.value))
const criteria = computed(() => searchRequest(text.value, selected.value))
const results = useCursorPage(async (after?: unknown) => {
  const request = searchRequest(text.value, selected.value, after)
  if (!request) return { rows: [] }
  if (!request.view) return queryItems(props.board, { ...request.body, ...atSequence() })
  return runView(request.view, request.crossBoard ? request.body : { ...request.body, ...atSequence() })
}, row => row.id, denied)
const { rows, after, error, loaded, pending, incomplete } = results

function atSequence() {
  return props.sequence === undefined ? {} : { min_seq: props.sequence }
}
function setText(value?: string) {
  text.value = value ?? ''
  selection.value = undefined
}
function setView(value?: string) {
  selection.value = value ?? undefined
  if (value) text.value = ''
}
function refresh() {
  return Promise.all([views.load(), criteria.value ? results.load() : undefined])
}
defineExpose({ refresh })

watch(() => props.board, () => {
  text.value = ''
  selection.value = undefined
  views.reset()
  void views.load()
}, { immediate: true })
watch([() => text.value.trim(), selection, () => props.board], (_, __, onCleanup) => {
  results.reset()
  if (!criteria.value) return
  const timer = setTimeout(results.load, selection.value ? 0 : 220)
  onCleanup(() => clearTimeout(timer))
})
watch(() => props.sequence, () => { if (criteria.value && loaded.value) void results.load() })
</script>

<template>
  <section class="search-panel" aria-label="Work issue search">
    <div class="search-controls">
      <div>
        <label :for="id + '-query'">Search issues</label>
        <InputText :id="id + '-query'" type="search" :model-value="text" placeholder="Key, title, or description" fluid @update:model-value="setText" />
      </div>
      <div>
        <label :for="id + '-views'">Saved search</label>
        <Select :input-id="id + '-views'" :model-value="selection" :options="savedViews" option-label="title" option-value="view_id"
          :aria-busy="loadingViews" placeholder="Choose a saved search" show-clear fluid @update:model-value="setView">
          <template #footer>
            <span v-if="viewsError" role="alert">Could not load saved searches.</span>
            <Button v-if="moreViews || viewsError" type="button" text size="small"
              :label="viewsError ? 'Retry' : 'Load more saved searches'" @click.stop="viewsError ? views.retry() : views.load(true)" />
          </template>
        </Select>
      </div>
    </div>
    <div v-if="criteria" class="search-results" :aria-busy="pending">
      <div v-if="error" class="kx-notice error search-failure" role="alert">
        <span>{{ problem(error).message }}</span>
        <small v-if="problem(error).code">{{ problem(error).code }}</small>
        <Button type="button" label="Retry search" text size="small" @click="results.retry()" />
      </div>
      <RowsSkeleton v-else-if="!loaded" label="Searching issues…" />
      <p v-else-if="incomplete" class="kx-notice" role="status">Search returned partial results. Try a narrower search.</p>
      <EmptyState v-else-if="!rows.length" icon="tabler:search" title="No matching issues." role="status" />
      <SearchResults v-if="rows.length" :rows="rows" :schema="schema" @open="emit('open', $event)" />
      <Button v-if="after" type="button" severity="secondary" outlined size="small" label="Load more"
        :loading="pending" @click="results.load(true)" />
    </div>
  </section>
</template>
