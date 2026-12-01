# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# WCL customization: the problems found by the last health watch run, for the warning in the app
# (see Wcl::HealthWatch). Reads the stored result, so polling it costs nothing.
class WclHealthController < ApplicationController
  prepend_before_action :authenticate_and_authorize!

  # GET /api/v1/wcl/health
  def show
    state = Wcl::HealthWatch.state
    render json: { issues: state['issues'] || [], since: state['since'], checked_at: state['checked_at'] }
  end
end
