# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# WCL customization: one product name and priorities as words (see Wcl::Setup.product_name and
# Wcl::Setup.priority_labels).
class WclProductNameAndPriorityLabels < ActiveRecord::Migration[7.2]
  def up
    # return if it's a new setup (the seeds run Wcl::Setup)
    return if !Setting.exists?(name: 'system_init_done')

    Wcl::Setup.product_name
    Wcl::Setup.priority_labels
  end
end
