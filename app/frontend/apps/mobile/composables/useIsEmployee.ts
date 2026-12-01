// Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

import { computed } from 'vue'

import { useSessionStore } from '#shared/stores/session.ts'

// WCL customization: employees are users with the customer role only; agents who are also
//   customers keep the agent screens.
export const useIsEmployee = () => {
  const session = useSessionStore()

  return computed(
    () => session.hasPermission('ticket.customer') && !session.hasPermission('ticket.agent'),
  )
}
