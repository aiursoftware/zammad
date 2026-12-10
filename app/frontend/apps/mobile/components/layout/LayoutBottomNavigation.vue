<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->
<script setup lang="ts">
import { computed, toRef } from 'vue'

import CommonUserAvatar from '#shared/components/CommonUserAvatar/CommonUserAvatar.vue'
import { useOnlineNotificationCount } from '#shared/entities/online-notification/composables/useOnlineNotificationCount.ts'
import { useSessionStore } from '#shared/stores/session.ts'

import { useIsEmployee } from '#mobile/composables/useIsEmployee.ts'

const user = toRef(useSessionStore(), 'user')
// The same variables as the push cleanup, so the client holds one subscription.
const { unseenCount } = useOnlineNotificationCount({ withPushTags: true })

// WCL customization: employees get labelled tabs for what they do most.
const isEmployee = useIsEmployee()

const notificationCount = computed(() => {
  if (!unseenCount.value) return ''
  if (unseenCount.value > 99) return '99+'
  return unseenCount.value.toString()
})
</script>

<template>
  <footer class="bottom-navigation fixed bottom-0 z-10 w-full bg-gray-light backdrop-blur-lg">
    <div v-if="isEmployee" class="flex h-16 w-full items-center text-center font-medium text-gray">
      <CommonLink
        link="/"
        class="flex flex-1 flex-col items-center gap-0.5"
        exact-active-class="text-blue"
      >
        <CommonIcon name="home" size="small" decorative />
        <span class="text-[11px] leading-tight whitespace-nowrap">{{ $t('Overview') }}</span>
      </CommonLink>
      <CommonLink
        link="/tickets/view"
        class="flex flex-1 flex-col items-center gap-0.5"
        active-class="text-blue"
      >
        <CommonIcon name="all-tickets" size="small" decorative />
        <span class="text-[11px] leading-tight whitespace-nowrap">{{ $t('My Tickets') }}</span>
      </CommonLink>
      <CommonLink
        link="/tickets/create"
        class="flex flex-1 flex-col items-center gap-0.5"
        exact-active-class="text-blue"
      >
        <CommonIcon name="add" size="small" decorative />
        <span class="text-[11px] leading-tight whitespace-nowrap">{{ $t('New Request') }}</span>
      </CommonLink>
      <CommonLink
        link="/notifications"
        exact-active-class="text-blue"
        class="relative flex flex-1 flex-col items-center gap-0.5"
      >
        <div
          v-if="notificationCount"
          role="status"
          :aria-label="$t('Unread notifications')"
          class="absolute -top-1 h-4 min-w-4 rounded-full bg-blue px-1 text-center text-xs/snug text-black ltr:ml-6 rtl:mr-6"
        >
          {{ notificationCount }}
        </div>
        <CommonIcon name="notification-subscribed" size="small" decorative />
        <span class="text-[11px] leading-tight whitespace-nowrap">{{ $t('Notifications') }}</span>
      </CommonLink>
      <CommonLink
        link="/account"
        class="group flex flex-1 flex-col items-center gap-0.5"
        exact-active-class="user-active text-blue"
      >
        <CommonUserAvatar
          v-if="user"
          :entity="user"
          class="group-[.user-active]:rounded-full group-[.user-active]:ring-2 group-[.user-active]:ring-blue"
          size="xs"
          personal
        />
        <span class="text-[11px] leading-tight whitespace-nowrap">{{ $t('Account') }}</span>
      </CommonLink>
    </div>
    <div v-else class="flex h-14 w-full items-center text-center">
      <CommonLink link="/" class="flex flex-1 justify-center" exact-active-class="text-blue">
        <CommonIcon name="home" />
      </CommonLink>
      <CommonLink
        link="/notifications"
        :aria-label="$t('Notifications')"
        exact-active-class="text-blue"
        class="relative flex flex-1 justify-center"
      >
        <div
          v-if="notificationCount"
          role="status"
          :aria-label="$t('Unread notifications')"
          class="absolute h-4 min-w-4 rounded-full bg-blue px-1 text-center text-xs/snug text-black ltr:ml-4 rtl:mr-4"
        >
          {{ notificationCount }}
        </div>
        <CommonIcon name="notification-subscribed" decorative />
      </CommonLink>
      <CommonLink
        link="/account"
        class="group flex flex-1 justify-center"
        exact-active-class="user-active"
      >
        <CommonUserAvatar
          v-if="user"
          :entity="user"
          class="group-[.user-active]:rounded-full group-[.user-active]:ring-2 group-[.user-active]:ring-blue"
          size="small"
          personal
        />
      </CommonLink>
    </div>
  </footer>
</template>

<style scoped>
.bottom-navigation {
  padding-bottom: env(safe-area-inset-bottom);
}
</style>
