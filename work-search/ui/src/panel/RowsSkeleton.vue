<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
<script setup lang="ts">
import Skeleton from 'primevue/skeleton'

withDefaults(defineProps<{ label: string; rows?: number }>(), { rows: 5 })
</script>

<template>
  <div class="search-skeleton" role="status">
    <span class="search-visually-hidden">{{ label }}</span>
    <Skeleton v-for="row in rows" :key="row" animation="none" height="28px" aria-hidden="true" />
  </div>
</template>
