<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<script setup lang="ts">
import { useApplicationStore } from '#shared/stores/application.ts'

defineProps<{
  title: string
  subtitle?: string
}>()

const application = useApplicationStore()
</script>

<template>
  <!-- WCL customization: the logo is in the photo header above (Login.vue); here only the title of
    the card, centred. -->
  <div class="mb-6 flex flex-col items-center gap-1 text-center">
    <h1 class="text-[26px] font-bold tracking-tight">
      {{ $t(title) }}
    </h1>
    <p v-if="subtitle" class="text-base text-gray">{{ subtitle }}</p>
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
      class="mb-4 rounded-xl border-s-4 border-blue bg-blue-highlight px-4 py-2 text-center text-white **:bg-transparent! **:text-center! **:text-inherit!"
      v-html="$c.maintenance_login_message"
    ></div>
  </template>
</template>
