# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# WCL customization: team-wide numbers on the agent dashboard (see dashboard.coffee). Counts every
#   ticket the agent may read - the groups (teams) they have access to - not just their own, which
#   is what Zammad's "My Stats" widgets show. Also the latest of those tickets, for "Recent tickets".
class WclTeamStatsController < ApplicationController
  prepend_before_action :authenticate_and_authorize!

  # Same grouping as the employee Overview (WclMyRequestsController). Merged and removed tickets
  #   are left out everywhere.
  GROUPS = WclMyRequestsController::GROUPS

  # GET /api/v1/wcl/team_stats
  def show
    tickets = TicketPolicy::ReadScope.new(current_user).resolve.where(state_id: listed_state_ids)
    by_type = tickets.joins(state: :state_type).group('ticket_state_types.name').count

    counts = GROUPS.transform_values { |types| types.sum { |type| by_type[type].to_i } }
    counts[:total] = by_type.values.sum

    render json: { counts: counts, recent: WclMyRequestsController.recent(tickets) }
  end

  private

  def listed_state_ids
    Ticket::State.joins(:state_type).where.not(ticket_state_types: { name: %w[merged removed] }).pluck(:id)
  end
end
