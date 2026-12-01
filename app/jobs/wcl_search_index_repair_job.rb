# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# WCL customization: Admin > System > Search index > "Fix now" (see Wcl::SearchIndexHealth).
class WclSearchIndexRepairJob < ApplicationJob
  def perform
    Wcl::SearchIndexHealth.repair!
  end
end
