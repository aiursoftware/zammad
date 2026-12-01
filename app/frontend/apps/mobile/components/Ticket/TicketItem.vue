<!-- Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/ -->

<script setup lang="ts">
import { computed, toRef } from 'vue'

import CommonTicketPriorityIndicator from '#mobile/components/CommonTicketPriorityIndicator/CommonTicketPriorityIndicator.vue'
import CommonTicketStateIndicator from '#mobile/components/CommonTicketStateIndicator/CommonTicketStateIndicator.vue'
import { useEditedBy } from '#mobile/composables/useEditedBy.ts'
import { useIsEmployee } from '#mobile/composables/useIsEmployee.ts'

import { employeeStateLabel } from './employeeStateLabel.ts'
import { type TicketItemData } from './types.ts'

export interface Props {
  entity: TicketItemData
}

const props = defineProps<Props>()

const { stringUpdated } = useEditedBy(toRef(props, 'entity'))

const customer = computed(() => {
  const { customer } = props.entity
  if (!customer) return ''
  const { fullname } = customer
  if (fullname === '-') return ''
  return fullname
})

// WCL customization: employees see their own requests only, so the row names the team handling it
//   instead of their own name, and spells out the status.
const isEmployee = useIsEmployee()
const subline = computed(() => (isEmployee.value ? props.entity.group?.name : customer.value))
</script>

<template>
  <div class="flex cursor-pointer ltr:pr-3 rtl:pl-3">
    <!-- Employees get the status as a labelled pill below the title instead. -->
    <div v-if="isEmployee" class="w-4" />
    <div v-else class="flex w-14 items-center justify-center">
      <CommonIcon
        v-if="entity.aiAgentRunning"
        role="status"
        :aria-label="$t('Currently processing this ticket…')"
        size="small"
        name="check-circle-no-ai"
      />
      <CommonTicketStateIndicator
        v-else
        :color-code="entity.stateColorCode"
        :label="entity.state.name"
      />
    </div>
    <div
      class="flex flex-1 items-center gap-1 overflow-hidden border-b border-white/10 py-3 text-gray-100 ltr:pr-2 rtl:pl-2"
    >
      <div class="flex-1 truncate">
        <span>
          #{{ entity.number }}
          <template v-if="subline">
            ·
            {{ subline }}
          </template>
        </span>
        <span class="mb-1 line-clamp-3 text-lg/5 font-bold whitespace-normal">
          <slot>
            {{ entity.title }}
          </slot>
        </span>
        <CommonTicketStateIndicator
          v-if="isEmployee"
          class="mb-1 w-fit"
          :color-code="entity.stateColorCode"
          :label="employeeStateLabel(entity.state.name)"
          pill
        />
        <div v-if="stringUpdated" data-test-id="stringUpdated" class="truncate text-gray">
          {{ stringUpdated }}
        </div>
      </div>
      <CommonTicketPriorityIndicator :priority="entity.priority" />
    </div>
  </div>
</template>
