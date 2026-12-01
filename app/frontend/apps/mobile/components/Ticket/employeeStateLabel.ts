// Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

// WCL customization: ticket states in words an employee understands. States not listed here (e.g.
//   ones an admin adds later) keep their own name.
const EMPLOYEE_STATE_LABELS: Record<string, string> = {
  new: __('Received'),
  open: __('In progress'),
  'in progress': __('In progress'),
  'pending reminder': __('On hold'),
  'pending close': __('Solved'),
  'on hold': __('On hold'),
  closed: __('Solved'),
  merged: __('Merged'),
  rejected: __('Rejected'),
}

export const employeeStateLabel = (stateName: string) => EMPLOYEE_STATE_LABELS[stateName] ?? stateName
