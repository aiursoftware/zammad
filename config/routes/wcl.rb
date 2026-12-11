# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# WCL customization, see WclReportsController, WclOrganizationsController, WclBackupsController,
#   WclServerFilesController, WclSearchIndexController, WclHealthController,
#   WclMyRequestsController and WclTeamStatsController.
Zammad::Application.routes.draw do
  scope Rails.configuration.api_path do
    get 'wcl/attachment_rules',    to: 'wcl_reports#attachment_rules'
    get 'wcl/reports/maintenance', to: 'wcl_reports#maintenance'
    post 'wcl/organizations/assign_by_domain', to: 'wcl_organizations#assign_by_domain'
    get 'wcl/backups',          to: 'wcl_backups#index'
    post 'wcl/backups',         to: 'wcl_backups#create'
    post 'wcl/backups/delete',  to: 'wcl_backups#destroy_many'
    delete 'wcl/backups/:id',   to: 'wcl_backups#destroy'
    get 'wcl/server_files',          to: 'wcl_server_files#index'
    get 'wcl/server_files/view',     to: 'wcl_server_files#view'
    get 'wcl/server_files/download', to: 'wcl_server_files#download'
    get 'wcl/search_index',          to: 'wcl_search_index#show'
    post 'wcl/search_index/repair',  to: 'wcl_search_index#repair'
    get 'wcl/health',                to: 'wcl_health#show'
    get 'wcl/my_requests',           to: 'wcl_my_requests#show'
    get 'wcl/team_stats',            to: 'wcl_team_stats#show'
  end
end
