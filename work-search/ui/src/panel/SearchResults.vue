<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
<script setup lang="ts">
import Column from 'primevue/column'
import DataTable from 'primevue/datatable'
import Tag from 'primevue/tag'
import { computed } from 'vue'
import { stateLabel, stateSeverity, title } from '../model'
import { principal, usePrincipalNames } from '../principals'
import type { Issue, Schema } from '../types'

const props = defineProps<{ rows: Issue[]; schema: Schema }>()
const emit = defineEmits<{ open: [id: string] }>()
const priorities = computed(() => props.schema.fields.find(row => row.code === 'priority')?.options ?? [])
const name = usePrincipalNames(() => props.rows.map(row => row.values.assignee))

function priority(item: Issue) {
  const value = item.values.priority
  return typeof value === 'string' ? priorities.value.find(row => row.id === value)?.label ?? value : undefined
}
function typeLabel(item: Issue) {
  return props.schema.item_types.find(row => row.id === item.type)?.title ?? item.type
}
</script>

<template>
  <DataTable :value="rows" data-key="id" size="small" class="search-results-table" :pt="{ table: { 'aria-label': 'Search results' } }">
    <Column header="Issue">
      <template #body="{ data }">
        <button type="button" class="search-issue-link kx-focus-outline" :aria-label="data.key + ' ' + title(data)" :title="title(data)"
          @click="emit('open', data.id)">
          <span class="search-issue-key">{{ data.key }}</span>
          <span dir="auto" class="search-issue-title">{{ title(data) }}</span>
          <small class="search-issue-type">{{ typeLabel(data) }}</small>
        </button>
      </template>
    </Column>
    <Column header="Status" header-class="search-result-status" body-class="search-result-status">
      <template #body="{ data }"><Tag :value="stateLabel(schema, data)" :severity="stateSeverity(schema, data)" class="kx-tag-sm" /></template>
    </Column>
    <Column header="Priority" header-class="search-result-extra" body-class="search-result-extra">
      <template #body="{ data }">
        <span v-if="priority(data)">{{ priority(data) }}</span>
        <span v-else class="search-empty-value" aria-label="No priority">—</span>
      </template>
    </Column>
    <Column header="Assignee" header-class="search-result-extra" body-class="search-result-extra">
      <template #body="{ data }">
        <span v-if="principal(data.values.assignee)">{{ name(data.values.assignee) ?? 'Person unavailable' }}</span>
        <span v-else class="search-empty-value" aria-label="Unassigned">—</span>
      </template>
    </Column>
  </DataTable>
</template>
