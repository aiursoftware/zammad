<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<script setup lang="ts">
import { computed } from 'vue'
import { useRoute, useRouter } from 'vue-router'

import CommonLogo from '#shared/components/CommonLogo/CommonLogo.vue'
import {
  useNotifications,
  NotificationTypes,
} from '#shared/components/CommonNotifications/index.ts'
import useLoginTwoFactor from '#shared/composables/authentication/useLoginTwoFactor.ts'
import { useThirdPartyAuthentication } from '#shared/composables/authentication/useThirdPartyAuthentication.ts'
import { useThirdPartyAuthenticationAutoRedirect } from '#shared/composables/authentication/useThirdPartyAuthenticationAutoRedirect.ts'
import { usePublicLinks } from '#shared/composables/usePublicLinks.ts'
import type UserError from '#shared/errors/UserError.ts'
import { EnumPublicLinksScreen } from '#shared/graphql/types.ts'
import { useApplicationStore } from '#shared/stores/application.ts'

import CommonLoader from '#mobile/components/CommonLoader/CommonLoader.vue'

import LoginCredentialsForm from '../components/LoginCredentialsForm.vue'
import LoginFooter from '../components/LoginFooter.vue'
import LoginHeader from '../components/LoginHeader.vue'
import LoginInstallApp from '../components/LoginInstallApp.vue'
import LoginRecoveryCode from '../components/LoginRecoveryCode.vue'
import LoginThirdParty from '../components/LoginThirdParty.vue'
import LoginTwoFactor from '../components/LoginTwoFactor.vue'
import LoginTwoFactorMethods from '../components/LoginTwoFactorMethods.vue'

const route = useRoute()
const router = useRouter()

const { notify, clearAllNotifications } = useNotifications()

// Output a hint when the session is no longer valid.
// This could happen because the session was deleted on the server.
if (route.query.invalidatedSession === '1') {
  notify({
    id: 'invalid-session',
    message: __('The session is no longer valid. Please log in again.'),
    type: NotificationTypes.Warn,
  })

  router.replace({ name: 'Login' })
}

const {
  loginFlow,
  askTwoFactor,
  twoFactorPlugin,
  twoFactorAllowedMethods,
  updateState,
  updateSecondFactor,
  hasAlternativeLoginMethod,
  goBack,
  statePreviousMap,
  loginPageTitle,
} = useLoginTwoFactor(clearAllNotifications)

const application = useApplicationStore()

const { links } = usePublicLinks(EnumPublicLinksScreen.Login)

const { enabledProviders, hasEnabledProviders } = useThirdPartyAuthentication()

const { isAutoRedirecting } = useThirdPartyAuthenticationAutoRedirect(enabledProviders)

const showPasswordLogin = computed(
  () => application.config.user_show_password_login || !hasEnabledProviders.value,
)

const finishLogin = () => {
  const { redirect: redirectUrl } = route.query
  if (typeof redirectUrl === 'string') {
    router.replace(redirectUrl)
  } else {
    router.replace('/')
  }
}

const showError = (error: UserError) => {
  notify({
    id: 'login-error',
    message: error.generalErrors[0],
    type: NotificationTypes.Error,
  })
}
</script>

<template>
  <CommonLoader v-if="isAutoRedirecting" class="min-h-screen" loading />
  <!-- WCL customization: a photo header with the brand (same look as the desktop sign-in page),
    with the sign-in card sliding over it. -->
  <div v-else class="flex h-full min-h-screen flex-col">
    <header :class="$style.hero" class="relative shrink-0 overflow-hidden px-6 pb-24">
      <div class="relative mx-auto flex w-full max-w-md flex-col items-center text-center">
        <button
          v-if="statePreviousMap[loginFlow.state]"
          class="-ms-2 mb-2 flex size-11 cursor-pointer items-center justify-center self-start"
          :aria-label="__('Go back')"
          @click="goBack"
        >
          <CommonIcon name="chevron-left" decorative />
        </button>
        <div :class="$style.wordmark">
          <CommonLogo :class="$style.logo" />
        </div>
        <p :class="$style.product">{{ $c.product_name }}</p>
        <p v-if="loginFlow.state === 'credentials'" :class="$style.tagline">
          {{ $t('Manage requests, operations and support anytime, anywhere.') }}
        </p>
      </div>
    </header>
    <div
      :class="$style.sheet"
      class="relative z-10 mx-3 -mt-20 flex flex-1 flex-col items-center rounded-3xl px-5 pt-7 pb-4"
    >
      <main class="w-full max-w-md">
        <div class="flex grow flex-col justify-center">
          <div class="mb-5 grow">
            <LoginHeader
              :title="loginFlow.state === 'credentials' ? __('Welcome back') : loginPageTitle"
              :subtitle="
                loginFlow.state === 'credentials'
                  ? $t('Sign in to your %s', $c.product_name)
                  : undefined
              "
            />
            <LoginCredentialsForm
              v-if="loginFlow.state === 'credentials' && showPasswordLogin"
              @ask-two-factor="askTwoFactor"
              @error="showError"
              @finish="finishLogin"
            />
            <LoginTwoFactor
              v-else-if="loginFlow.state === '2fa' && twoFactorPlugin && loginFlow.credentials"
              :credentials="loginFlow.credentials"
              :two-factor="twoFactorPlugin"
              @error="showError"
              @finish="finishLogin"
            />
            <LoginRecoveryCode
              v-else-if="loginFlow.state === 'recovery-code' && loginFlow.credentials"
              :credentials="loginFlow.credentials"
              @error="showError"
              @finish="finishLogin"
            />
            <LoginTwoFactorMethods
              v-else-if="loginFlow.state === '2fa-select'"
              :methods="twoFactorAllowedMethods"
              :recovery-codes-available="loginFlow.recoveryCodesAvailable"
              @select="updateSecondFactor"
              @use-recovery-code="updateState('recovery-code')"
            />
          </div>
        </div>
        <section
          v-if="
            (loginFlow.state === '2fa' || loginFlow.state === 'recovery-code') &&
            hasAlternativeLoginMethod
          "
          class="text-center"
        >
          {{ $t('Having problems?') }}
          <button
            class="cursor-pointer pb-2 leading-4 font-medium text-gray"
            @click.prevent="updateState('2fa-select')"
          >
            {{ $t('Try another method') }}
          </button>
        </section>
      </main>
      <LoginThirdParty
        v-if="hasEnabledProviders && loginFlow.state === 'credentials'"
        :providers="enabledProviders"
      />
      <section v-if="!showPasswordLogin" class="mb-6 w-full max-w-md text-center">
        <p>
          {{
            $t(
              'If you have problems with the third-party login you can request a one-time password login as an admin.',
            )
          }}
        </p>
        <CommonLink link="/#admin_password_auth" class="font-medium text-gray">
          {{ $t('Request the password login here.') }}
        </CommonLink>
      </section>
      <div
        v-if="loginFlow.state !== 'credentials' && !hasAlternativeLoginMethod"
        class="pb-2 leading-4 font-medium text-gray"
      >
        {{ $t('Contact the administrator if you have any problems logging in.') }}
      </div>
      <!-- WCL customization: no "Continue to desktop" here. Before signing in nobody knows who is
      an agent, and an employee who taps it is kept on the desktop app; agents find it in Account. -->
      <nav
        v-if="links.length"
        class="mt-4 flex w-full max-w-md flex-wrap items-center justify-center gap-1"
      >
        <template v-for="link in links" :key="link.id">
          <CommonLink
            :link="link.link"
            :title="link.description"
            :open-in-new-tab="link.newTab"
            class="leading-4 font-medium tracking-wide text-gray after:ml-1 after:font-medium after:text-gray-200 after:content-['|'] last:after:content-none"
          >
            {{ $t(link.title) }}
          </CommonLink>
        </template>
      </nav>
      <LoginInstallApp v-if="loginFlow.state === 'credentials'" />
      <LoginFooter />
    </div>
  </div>
</template>

<style module>
.hero {
  padding-top: calc(env(safe-area-inset-top) + 1.5rem);
  color: #002b39;
  background:
    linear-gradient(
      180deg,
      rgb(234 246 252 / 0.92) 0%,
      rgb(234 246 252 / 0.55) 45%,
      transparent 75%
    ),
    url('/assets/images/wcl-hero-sm.jpg') 80% 100% / cover no-repeat,
    #dff1fb;
  min-height: 300px;
}

.wordmark {
  display: flex;
  align-items: center;
  gap: 10px;
  font-size: 19px;
  font-weight: 700;
  letter-spacing: -0.01em;
}

.logo {
  width: auto !important;
  height: 60px !important;
  max-width: min(260px, 100%) !important;
  padding: 3px 8px;
  border-radius: 12px;
  object-fit: contain;
  background: #fff;
}

.product {
  margin-top: 10px;
  font-size: 26px;
  font-weight: 800;
  line-height: 1.15;
  letter-spacing: -0.02em;
  color: #00617f; /* Primary Teal: 6:1 or more on the light header photo */
}

.tagline {
  max-width: 300px;
  margin-top: 6px;
  color: #33495a;
  font-size: 15px;
  line-height: 1.45;
}

.sheet {
  /* fields stand out on the white card: a light blue-gray well instead of white on white */
  --color-gray-500: #f3f7fa;

  border: 1px solid #dde6ed;
  background: #fff;
  box-shadow:
    0 1px 2px rgb(0 43 57 / 0.05),
    0 24px 60px -28px rgb(0 43 57 / 0.35);
}
</style>
