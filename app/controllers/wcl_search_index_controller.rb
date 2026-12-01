# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# WCL customization: Admin > System > Search index (see Wcl::SearchIndexHealth).
class WclSearchIndexController < ApplicationController
  prepend_before_action :authenticate_and_authorize!

  # GET /api/v1/wcl/search_index
  def show
    render json: Wcl::SearchIndexHealth.status
  rescue Wcl::SearchIndexHealth::Error => e
    render json: { error: e.message }, status: :unprocessable_content
  end

  # POST /api/v1/wcl/search_index/repair
  def repair
    WclSearchIndexRepairJob.perform_later if !Wcl::SearchIndexHealth.running?
    render json: { running: true }
  end
end
