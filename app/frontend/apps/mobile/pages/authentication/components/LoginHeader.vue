<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<script setup lang="ts">
import CommonLogo from '#shared/components/CommonLogo/CommonLogo.vue'
import { useApplicationStore } from '#shared/stores/application.ts'

defineProps<{
  title: string
}>()

const application = useApplicationStore()
</script>

<template>
  <!-- WCL customization: the logo on a light tile (company logos are usually made for a white
    background), then the title, left-aligned under the brand header. -->
  <div class="mb-6 flex flex-col items-start gap-4">
    <div class="rounded-xl bg-white px-4 py-3">
      <CommonLogo class="max-h-16! max-w-56!" />
    </div>
    <h1 class="text-2xl font-bold">
      {{ $t(title) }}
    </h1>
  </div>
  <template v-if="application.isMaintenanceModeActive">
    <div class="mb-4 flex items-center rounded-xl bg-red px-4 py-2 text-white">
      {{
        $t(
          'Zammad is currently in maintenance mode. Only administrators can log in. Please wait until the maintenance window is over.',
        )
      }}
    </div>
  </template>
  <template v-if="$c.maintenance_login && $c.maintenance_login_message">
    <!-- eslint-disable vue/no-v-html -->
    <div
      class="mb-4 rounded-xl bg-gray-500 px-4 py-2 text-center text-white **:text-center!"
      v-html="$c.maintenance_login_message"
    ></div>
  </template>
</template>
