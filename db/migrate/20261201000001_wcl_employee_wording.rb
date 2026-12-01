# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# WCL customization: plain wording for employees (Wcl::Setup.employee_wording), no self sign-up
# (HR creates the staff accounts) and no state field for employees on a ticket
# (Wcl::Setup.customers_no_state_on_edit); agents' overviews show state, priority and last update
# (Wcl::Setup.agent_overview_columns).
class WclEmployeeWording < ActiveRecord::Migration[7.2]
  def up
    # return if it's a new setup (the seeds run Wcl::Setup)
    return if !Setting.exists?(name: 'system_init_done')

    Wcl::Setup.employee_wording
    Wcl::Setup.customers_no_state_on_edit
    Wcl::Setup.agent_overview_columns
    Setting.set('user_create_account', false)
  end
end
