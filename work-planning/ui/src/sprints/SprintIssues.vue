<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
<script setup lang="ts">
import Column from 'primevue/column'
import DataTable from 'primevue/datatable'
import Tag from 'primevue/tag'
import { computed } from 'vue'
import { hasPoints, stateLabel, stateSeverity, title } from '../model'
import type { Issue, Schema } from '../types'

const props = defineProps<{ rows: Issue[]; schema: Schema }>()
const emit = defineEmits<{ open: [id: string] }>()
const points = computed(() => hasPoints(props.schema))

function typeLabel(item: Issue) {
  return props.schema.item_types.find(row => row.id === item.type)?.title ?? item.type
}
</script>

<template>
  <DataTable :value="rows" data-key="id" size="small" class="planning-issues" :pt="{ table: { 'aria-label': 'Sprint issues' } }">
    <Column header="Issue">
      <template #body="{ data }">
        <button type="button" class="planning-issue-link kx-focus-outline" :aria-label="data.key + ' ' + title(data)" :title="title(data)"
          @click="emit('open', data.id)">
          <span class="planning-issue-key">{{ data.key }}</span>
          <span dir="auto" class="planning-issue-title">{{ title(data) }}</span>
          <small class="planning-issue-type">{{ typeLabel(data) }}</small>
        </button>
      </template>
    </Column>
    <Column header="Status" header-class="planning-issue-status" body-class="planning-issue-status">
      <template #body="{ data }"><Tag :value="stateLabel(schema, data)" :severity="stateSeverity(schema, data)" class="kx-tag-sm" /></template>
    </Column>
    <Column v-if="points" header="Points" header-class="planning-issue-points" body-class="planning-issue-points">
      <template #body="{ data }">
        <span v-if="typeof data.values.story_points === 'number'">{{ data.values.story_points }}</span>
        <span v-else class="planning-empty-value" aria-label="No estimate">—</span>
      </template>
    </Column>
  </DataTable>
</template>
