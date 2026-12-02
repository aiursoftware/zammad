<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<script setup lang="ts">
import { computed } from 'vue'

import { browser, os } from '#shared/utils/browser.ts'
import { isStandalone, usePWASupport } from '#shared/utils/pwa.ts'

// WCL customization: how to put the support desk on the home screen, on the phone itself (the
//   desktop sign-in page shows the same steps next to a QR code). Hidden inside the installed app.
const { canInstallPWA, installPWA } = usePWASupport()

const isIOS = Boolean(os.name?.includes('iOS'))
const isAndroid = Boolean(os.name?.includes('Android'))
const isSafari = Boolean(browser.name?.includes('Safari'))

const visible = computed(() => !isStandalone())
</script>

<template>
  <section
    v-if="visible"
    class="mt-6 w-full max-w-md rounded-xl bg-gray-500 p-5 text-left"
    :aria-label="$t('Get the app on your phone')"
  >
    <h2 class="text-lg font-semibold">{{ $t('Get the app on your phone') }}</h2>
    <p class="mt-1 text-base text-white/70">
      {{ $t('No app store needed. It takes less than a minute.') }}
    </p>

    <FormKit
      v-if="canInstallPWA"
      variant="submit"
      type="button"
      wrapper-class="mt-4 flex grow justify-center items-center"
      input-class="py-2 px-4 w-full h-11 text-base rounded-xl select-none"
      @click="installPWA"
    >
      {{ $t('Install app') }}
    </FormKit>

    <template v-else>
      <div v-if="!isAndroid" class="mt-4">
        <h3 class="text-base font-semibold">{{ $t('iPhone') }}</h3>
        <ol class="mt-1 list-decimal space-y-1 text-base ltr:pl-5 rtl:pr-5">
          <li v-if="isIOS && !isSafari">{{ $t('Open this page in Safari.') }}</li>
          <li>{{ $t('Tap the Share button (the square with an arrow) at the bottom.') }}</li>
          <li>{{ $t('Scroll down and tap "Add to Home Screen", then "Add".') }}</li>
        </ol>
      </div>
      <div v-if="!isIOS" class="mt-4">
        <h3 class="text-base font-semibold">{{ $t('Android') }}</h3>
        <ol class="mt-1 list-decimal space-y-1 text-base ltr:pl-5 rtl:pr-5">
          <li>{{ $t('Tap the menu (⋮) at the top right of Chrome.') }}</li>
          <li>{{ $t('Tap "Install app" or "Add to Home screen".') }}</li>
        </ol>
      </div>
    </template>

    <p class="mt-4 text-sm text-white/70">
      {{ $t('The %s icon then opens the app full screen, like any other app.', $c.product_name) }}
    </p>

    <a
      class="mt-4 inline-flex min-h-11 items-center gap-2 text-base text-blue underline"
      href="/assets/images/wcl-support-desk-qr.png"
      download="WCL-Support-Desk-QR.png"
    >
      <CommonIcon name="arrow-down" size="small" decorative />
      {{ $t('Save the QR code to share it') }}
    </a>
  </section>
</template>
