# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# WCL customization: hourly repair of the search index (Wcl::Setup.search_index_repair_schedule).
class WclSearchIndexRepair < ActiveRecord::Migration[7.2]
  def up
    # return if it's a new setup (the seeds run Wcl::Setup)
    return if !Setting.exists?(name: 'system_init_done')

    Wcl::Setup.search_index_repair_schedule
  end
end
