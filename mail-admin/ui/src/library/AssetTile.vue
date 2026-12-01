<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { Icon } from '@iconify/vue'
import type { Asset } from '../types'
import { acquireImage } from './images'

// The image itself; while it loads, or when it cannot be read, the tile shows the image's format.
const props = defineProps<{ name: string; revision: number; asset?: Asset; large?: boolean; alt?: string }>()
const url = ref<string>()
watch(() => [props.name, props.revision] as const, async ([name, revision], _, onCleanup) => {
  url.value = undefined
  const image = acquireImage(name, revision)
  let active = true
  onCleanup(() => {
    active = false
    image.release()
  })
  const loaded = await image.url
  if (active) url.value = loaded
}, { immediate: true })
const format = computed(() => props.asset?.content_type?.replace(/^image\//, '').replace('jpeg', 'jpg').toUpperCase() ?? '')
</script>

<template>
  <span class="mail-asset-tile" :class="{ 'mail-asset-tile-large': large }">
    <img v-if="url" :src="url" :alt="alt ?? ''">
    <template v-else><Icon icon="tabler:photo" aria-hidden="true" /><span v-if="format" aria-hidden="true">{{ format }}</span></template>
  </span>
</template>
