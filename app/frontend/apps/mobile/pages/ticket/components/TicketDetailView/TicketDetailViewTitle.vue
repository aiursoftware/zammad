<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<script setup lang="ts">
import { computed, toRef } from 'vue'

import CommonOrganizationAvatar from '#shared/components/CommonOrganizationAvatar/CommonOrganizationAvatar.vue'
import CommonUserAvatar from '#shared/components/CommonUserAvatar/CommonUserAvatar.vue'
import { useTicketChannel } from '#shared/entities/ticket/composables/useTicketChannel.ts'
import { useTicketView } from '#shared/entities/ticket/composables/useTicketView.ts'
import type { TicketById } from '#shared/entities/ticket/types.ts'
import { isSystemUser } from '#shared/entities/user/utils/isSystemUser.ts'
import { useLocaleStore } from '#shared/stores/locale.ts'

import CommonTicketEscalationIndicator from '#mobile/components/CommonTicketEscalationIndicator/CommonTicketEscalationIndicator.vue'
import CommonTicketPriorityIndicator from '#mobile/components/CommonTicketPriorityIndicator/CommonTicketPriorityIndicator.vue'
import CommonTicketStateIndicator from '#mobile/components/CommonTicketStateIndicator/CommonTicketStateIndicator.vue'
import { employeeStateLabel } from '#mobile/components/Ticket/employeeStateLabel.ts'
import { useIsEmployee } from '#mobile/composables/useIsEmployee.ts'

interface Props {
  ticket: TicketById
}

const props = defineProps<Props>()

const ticketReactive = toRef(props, 'ticket')

// TODO: Maybe in the future we can hide additional information (e.g. the priority) directly with the graphql query for
//  the ticket details (similar to the ticket list).
const { isTicketAgent, isTicketEditable } = useTicketView(ticketReactive)

const { hasChannelAlert, channelAlert } = useTicketChannel(ticketReactive)

const locale = useLocaleStore()

const isSystemCustomer = computed(() => isSystemUser(props.ticket.customer))

const customer = computed(() => {
  const { customer } = props.ticket
  if (!customer || isSystemCustomer.value) return ''
  return customer.fullname
})

const hasCustomerLine = computed(() => Boolean(customer.value || props.ticket.organization))

// WCL customization: employees see who has their request instead of their own name.
const isEmployee = useIsEmployee()

const handler = computed(() => {
  const { owner } = props.ticket
  if (!owner || isSystemUser(owner)) return ''
  return [owner.firstname, owner.lastname].filter(Boolean).join(' ')
})
</script>

<template>
  <div data-test-id="ticket-title" class="relative">
    <div class="border-b-[0.5px] border-white/10 bg-gray-600/90">
      <CommonLink
        class="flex px-4 py-5"
        data-test-id="title-content"
        :link="`/tickets/${ticket.internalId}/information`"
      >
        <div class="flex ltr:mr-3 rtl:ml-3">
          <CommonUserAvatar
            class="z-10"
            :entity="ticket.customer"
            :no-indicator="isSystemCustomer"
            :no-muted="isSystemCustomer"
          />
          <CommonOrganizationAvatar
            v-if="ticket.organization"
            class="z-0 ltr:-translate-x-1 rtl:translate-x-1"
            :entity="ticket.organization"
          />
        </div>
        <!-- Without the customer line, the title is centered on the avatar instead. -->
        <div
          class="overflow-hidden ltr:mr-1 rtl:ml-1"
          :class="{ 'ltr:-ml-1 rtl:-mr-1': ticket.organization, 'pt-1.75': !hasCustomerLine }"
        >
          <div v-if="isEmployee && ticket.group" class="truncate text-sm/4 text-gray-100">
            {{ ticket.group.name }}
          </div>
          <div v-else-if="hasCustomerLine" class="flex text-sm/4 text-gray-100">
            <div
              class="truncate"
              :class="{
                'max-w-[80vw]': !ticket.organization,
                'max-w-[40vw]': ticket.organization,
              }"
            >
              {{ customer }}
            </div>
            <template v-if="ticket.organization">
              <div v-if="customer" class="px-1">·</div>
              <div class="max-w-[40vw] truncate">
                {{ ticket.organization.name }}
              </div>
            </template>
          </div>
          <h1 class="line-clamp-3 text-xl/7 font-bold wrap-break-word">
            {{ ticket.title }}
          </h1>
          <div class="mt-2 flex flex-wrap gap-2">
            <CommonTicketEscalationIndicator
              v-if="isTicketAgent && ticket.escalationAt"
              :escalation-at="ticket.escalationAt"
            />
            <CommonTicketStateIndicator
              :color-code="ticket.stateColorCode"
              :label="isEmployee ? employeeStateLabel(ticket.state.name) : ticket.state.name"
              pill
            />
            <CommonTicketPriorityIndicator v-if="isTicketAgent" :priority="ticket.priority" />
          </div>
          <p v-if="isEmployee" class="mt-2 text-sm text-gray-100">
            <template v-if="handler">{{ $t('Handled by %s', handler) }}</template>
            <template v-else>{{ $t('Waiting for someone in the team to pick it up') }}</template>
          </p>
        </div>
        <CommonIcon
          :name="`chevron-${locale.localeData?.dir === 'rtl' ? 'left' : 'right'}`"
          size="base"
          class="shrink-0 self-center ltr:-mr-2 ltr:ml-auto rtl:mr-auto rtl:-ml-2"
          decorative
        />
      </CommonLink>
    </div>
    <CommonAlert
      v-if="isTicketAgent && isTicketEditable && hasChannelAlert"
      class="rounded-b-lg"
      :variant="channelAlert?.variant"
    >
      {{ $t(channelAlert?.text, channelAlert?.textPlaceholder) }}
    </CommonAlert>
  </div>
</template>
