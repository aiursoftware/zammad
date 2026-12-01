# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# WCL customization: reports records the search cannot find (Admin > System > Monitoring), so a
# stale index shows up before staff notice missing customers. See Wcl::SearchIndexHealth.
module MonitoringHelper
  class HealthChecker
    class SearchIndex < Backend
      def run_health_check
        return if !SearchIndexBackend.enabled?

        Wcl::SearchIndexHealth.status(exact: false)[:models].each do |model|
          if model[:in_index].nil?
            response.issues.push "Search index for #{model[:name]} cannot be read (is Elasticsearch running?)"
          elsif model[:missing].positive?
            response.issues.push "Search index is missing #{model[:missing]} of #{model[:in_database]} #{model[:name]} records (Admin > System > Search index > Fix now)"
          end
        end
      end
    end
  end
end
