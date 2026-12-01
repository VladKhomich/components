<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
<script setup lang="ts">
import Accordion from 'primevue/accordion'
import AccordionContent from 'primevue/accordioncontent'
import AccordionHeader from 'primevue/accordionheader'
import AccordionPanel from 'primevue/accordionpanel'
import Button from 'primevue/button'
import Tag from 'primevue/tag'
import { computed, ref, shallowRef, watch } from 'vue'
import { useCursorPage } from '../cursor'
import { hasPoints, problem, sprintDates, memberPageLimit, sprintMemberQuery, sprintQuery, sprintTotalsQuery, title } from '../model'
import type { GroupPage, Issue, Schema, SprintTotal } from '../types'
import { boardRead, queryItems } from '../work'
import RowsSkeleton from './RowsSkeleton.vue'
import SprintClose from './SprintClose.vue'
import SprintIssues from './SprintIssues.vue'

const props = defineProps<{ board: string; canWrite: boolean; schema: Schema; sequence?: number }>()
const emit = defineEmits<{ open: [id: string]; changed: [sequence?: number]; denied: [problem: unknown] }>()
const selected = ref<string>()
const closing = shallowRef<Issue>()
const denied = (failed: unknown) => emit('denied', failed)
const states = ['active', 'planned', 'closed'] as const
type PeriodState = typeof states[number]
const stateLabel = { active: 'Active', planned: 'Upcoming', closed: 'Closed' }
const severity = { active: 'success', planned: 'info', closed: 'secondary' } as const
const atSequence = () => props.sequence === undefined ? {} : { min_seq: props.sequence }

function periodPage(state: PeriodState) {
  return useCursorPage((after?: unknown) => queryItems(props.board, { ...sprintQuery(state, after), ...atSequence() }, 'Sprints'),
    row => row.id, denied)
}
const active = periodPage('active')
const upcoming = periodPage('planned')
const closed = periodPage('closed')
const periods = { active, planned: upcoming, closed }
const destinations = computed(() => [...upcoming.rows.value, ...active.rows.value])

const members = useCursorPage((after?: unknown) => queryItems(props.board, {
  ...sprintMemberQuery(props.board, selected.value === 'backlog' ? undefined : selected.value, after), ...atSequence(),
}, 'Sprint issues'), row => row.id, denied)
const { rows, after, error: memberError, pending: memberPending, loaded: memberLoaded } = members

const totals = useCursorPage(async (groupAfter?: string) => {
  const page = await boardRead<GroupPage>(props.board, 'query', { ...sprintTotalsQuery(hasPoints(props.schema), groupAfter), ...atSequence() }, 'Sprint totals')
  return { rows: page.groups ?? [], after: page.group_after }
}, (row: SprintTotal) => row.value?.item ?? 'backlog', denied)
const loadingPeriods = computed(() => [active, upcoming, closed, totals].some(page => page.pending.value && !page.loaded.value))
const counts = computed(() => new Map(totals.rows.value.map(row => [row.value?.item ?? 'backlog', row])))

interface Panel { id: string; sprint?: Issue; state?: PeriodState; label: string; dates?: string }
const panels = computed<Panel[]>(() => [
  ...active.rows.value.map(row => panel(row, 'active')),
  ...upcoming.rows.value.map(row => panel(row, 'planned')),
  { id: 'backlog', label: 'Backlog' },
  ...closed.rows.value.map(row => panel(row, 'closed')),
])

function panel(sprint: Issue, state: PeriodState): Panel {
  return { id: sprint.id, sprint, state, label: title(sprint), dates: sprintDates(sprint) }
}
function select(value: string | number | (string | number)[] | null | undefined) {
  selected.value = typeof value === 'string' ? value : undefined
}
function total(id: string) {
  const row = counts.value.get(id)
  if (!row && (!totals.loaded.value || totals.after.value || totals.error.value)) return
  const count = row?.count ?? 0
  return count + (count === 1 ? ' issue' : ' issues') + (row?.measures?.points == null ? '' : ' · ' + row.measures.points + ' pts')
}

// Sprint totals size the placeholder like the rows Work returns.
function expectedRows(id: string) {
  const count = counts.value.get(id)?.count
  return count === undefined ? 5 : Math.max(1, Math.min(count, memberPageLimit) + Number(count > memberPageLimit))
}

async function load() {
  const board = props.board
  const remaining = Promise.all([upcoming.load(), closed.load(), totals.load()])
  await active.load()
  if (props.board !== board) return
  if (!selected.value) selected.value = active.rows.value[0]?.id ?? 'backlog'
  await remaining
}
function refresh() {
  return Promise.all([load(), selected.value ? members.load() : undefined])
}
defineExpose({ refresh })
function closedSprint(sequence?: number) {
  closing.value = undefined
  emit('changed', sequence)
  if (sequence === undefined) void refresh()
}

watch(() => props.board, () => {
  selected.value = undefined
  closing.value = undefined
  for (const page of [active, upcoming, closed, members, totals]) page.reset()
  void load()
}, { immediate: true })
watch(selected, value => {
  members.reset()
  if (value) void members.load()
})
watch(() => props.sequence, () => {
  void load()
  if (selected.value) void members.load()
})
</script>

<template>
  <section class="planning-sprints" aria-label="Sprint planning">
    <RowsSkeleton v-if="loadingPeriods" label="Loading sprints…" />
    <Accordion v-else :value="selected" @update:value="select">
      <AccordionPanel v-for="row in panels" :key="row.id" :value="row.id" :data-sprint="row.id">
        <AccordionHeader>
          <span class="planning-sprint-summary">
            <span class="planning-sprint-name"><strong dir="auto">{{ row.label }}</strong><small v-if="row.dates">{{ row.dates }}</small></span>
            <Tag v-if="row.state" :value="stateLabel[row.state]" :severity="severity[row.state]" class="kx-tag-sm" />
            <small v-if="total(row.id)" class="planning-sprint-total">{{ total(row.id) }}</small>
          </span>
        </AccordionHeader>
        <AccordionContent>
          <div v-if="selected === row.id" class="planning-sprint-issues">
            <Button v-if="row.state === 'active' && row.sprint && canWrite" class="planning-sprint-close" label="Close sprint"
              severity="secondary" outlined size="small" @click="closing = row.sprint" />
            <div v-if="memberError" class="kx-notice error" role="alert">
              <span>{{ problem(memberError).message }}</span>
              <Button text type="button" size="small" label="Retry issues" @click="members.retry()" />
            </div>
            <RowsSkeleton v-else-if="memberPending && !memberLoaded" label="Loading sprint issues…" :rows="expectedRows(row.id)" />
            <p v-else-if="memberLoaded && !rows.length" class="kx-empty-sub">No issues in this {{ row.sprint ? 'sprint' : 'backlog' }}.</p>
            <SprintIssues v-if="rows.length" :rows="rows" :schema="schema" @open="emit('open', $event)" />
            <Button v-if="after" type="button" severity="secondary" outlined size="small" label="Load more issues"
              :loading="memberPending" @click="members.load(true)" />
          </div>
        </AccordionContent>
      </AccordionPanel>
    </Accordion>
    <div v-for="state in states" :key="state">
      <div v-if="periods[state].error.value" class="kx-notice error" role="alert">
        <span>{{ problem(periods[state].error.value).message }}</span>
        <Button type="button" label="Retry sprints" size="small" text @click="periods[state].retry()" />
      </div>
      <Button v-if="periods[state].after.value" :label="'Load more ' + stateLabel[state].toLowerCase() + ' sprints'"
        type="button" text size="small" @click="periods[state].load(true)" />
    </div>
    <div v-if="totals.error.value" class="kx-notice error" role="alert">
      <span>Could not load sprint totals.</span>
      <Button type="button" label="Retry totals" size="small" text @click="totals.retry()" />
    </div>
    <Button v-if="totals.after.value" type="button" label="Load more totals" text size="small" @click="totals.load(true)" />
    <SprintClose v-if="closing" :board="board" :sprint="closing" :destinations="destinations"
      :default-destination="upcoming.rows.value[0]?.id" :can-write="canWrite"
      @close="closing = undefined" @changed="closedSprint" />
  </section>
</template>
