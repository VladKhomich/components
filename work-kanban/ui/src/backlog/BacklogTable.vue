<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
<script setup lang="ts">
import { Icon } from '@iconify/vue'
import Button from 'primevue/button'
import Column from 'primevue/column'
import DataTable from 'primevue/datatable'
import Menu from 'primevue/menu'
import type { MenuItem } from 'primevue/menuitem'
import { onDeactivated, ref, shallowRef } from 'vue'
import { principalRef, statusSeverity, type PresentationContext } from '../presentation/context'
import IssueAssignee from '../presentation/IssueAssignee.vue'
import IssuePriority from '../presentation/IssuePriority.vue'
import IssueStatus from '../presentation/IssueStatus.vue'
import IssueType from '../presentation/IssueType.vue'
import { titleOf, type ItemSummary, type QueryPage } from '../presentation/query'

const props = defineProps<{
  page: QueryPage
  pageIndex: number
  context: PresentationContext
  writable: boolean
  canEdit: boolean
  fetching: boolean
  pendingIds: ReadonlySet<string>
  person: (item: ItemSummary) => string | undefined
}>()
const emit = defineEmits<{
  open: [item: ItemSummary], page: [direction: -1 | 1], edit: [item: ItemSummary],
}>()
const menu = ref<InstanceType<typeof Menu>>()
const actions = shallowRef<MenuItem[]>([])
const viewport = ref<HTMLElement>()
onDeactivated(() => menu.value?.hide())

function status(item: ItemSummary) {
  return typeof item.state === 'string' ? item.state : Object.values(item.state).join(', ')
}
function actionMenu(event: MouseEvent, item: ItemSummary) {
  actions.value = [{ label: 'Edit fields', command: () => emit('edit', item) }]
  menu.value?.toggle(event)
}
function restore(item: string) {
  const button = viewport.value?.querySelector<HTMLElement>('[data-backlog-id="' + CSS.escape(item) + '"] button')
  if (button) button.focus()
  else viewport.value?.focus()
}
defineExpose({ restore })
</script>

<template>
  <section ref="viewport" class="kanban-backlog kx-focus-outline" aria-label="Backlog" tabindex="-1" :aria-busy="fetching">
    <DataTable :value="page.items" data-key="id" size="small" class="kanban-backlog-table"
      :pt="{ table: { 'aria-label': 'Backlog issues' } }">
      <template #empty><slot name="empty">No issues in the backlog.</slot></template>
      <Column header="Issue">
        <template #body="{ data }">
          <div class="kanban-backlog-issue" :data-backlog-id="data.id">
            <IssueType :type="data.type" :label="context.typeLabels[data.type]" />
            <button type="button" class="kanban-backlog-title kx-focus-outline"
              :aria-label="data.key + ' ' + titleOf(data)" :title="titleOf(data)" @click="emit('open', data)">
              <span class="kanban-backlog-key">{{ data.key }}</span>
              <span class="kanban-backlog-summary" dir="auto">{{ titleOf(data) }}</span>
            </button>
          </div>
        </template>
      </Column>
      <Column header="Status" header-class="kanban-backlog-status" body-class="kanban-backlog-status">
        <template #body="{ data }">
          <IssueStatus :label="context.statusLabels[status(data)] ?? status(data)"
            :tone="statusSeverity(context.statuses.find(state => state.id === status(data)))" />
        </template>
      </Column>
      <Column header="Priority" header-class="kanban-backlog-secondary" body-class="kanban-backlog-secondary">
        <template #body="{ data }">
          <IssuePriority v-if="typeof data.values.priority === 'string'" :priority="data.values.priority"
            :label="context.priorityLabels[data.values.priority]" text />
          <span v-else class="kanban-empty-value">—</span>
        </template>
      </Column>
      <Column header="Assignee" header-class="kanban-backlog-secondary" body-class="kanban-backlog-secondary">
        <template #body="{ data }">
          <IssueAssignee v-if="principalRef(data.values.assignee)" :id="principalRef(data.values.assignee)!.id" :name="person(data)" text />
          <span v-else class="kanban-empty-value">—</span>
        </template>
      </Column>
      <Column header="Points" header-class="kanban-backlog-secondary" body-class="kanban-backlog-secondary">
        <template #body="{ data }">
          <span v-if="typeof data.values.story_points === 'number'" class="kanban-points">{{ data.values.story_points }}</span>
          <span v-else class="kanban-empty-value">—</span>
        </template>
      </Column>
      <Column v-if="writable && canEdit" header-class="kanban-backlog-actions" body-class="kanban-backlog-actions">
        <template #header><span class="kanban-visually-hidden">Actions</span></template>
        <template #body="{ data }">
          <Button :aria-label="'Actions for ' + data.key" text size="small" severity="secondary"
            :disabled="pendingIds.has(data.id)" @click="actionMenu($event, data)">
            <template #icon><Icon icon="tabler:dots" /></template>
          </Button>
        </template>
      </Column>
    </DataTable>
    <div v-if="page.after || pageIndex" class="kanban-backlog-pager">
      <Button label="Previous" text size="small" severity="secondary" :disabled="!pageIndex || fetching" @click="emit('page', -1)" />
      <span aria-current="page">Page {{ pageIndex + 1 }}</span>
      <Button label="Next" text size="small" severity="secondary" :disabled="!page.after || fetching" @click="emit('page', 1)" />
    </div>
    <Menu ref="menu" :model="actions" popup />
  </section>
</template>
