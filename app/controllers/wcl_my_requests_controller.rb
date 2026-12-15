# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# WCL customization: the numbers and latest requests on the employee Overview page
#   (see wcl_employee_home.coffee). Only the signed-in person's own requests are counted.
class WclMyRequestsController < ApplicationController
  prepend_before_action :authenticate_and_authorize!

  RECENT_LIMIT = 6

  # Ticket state types per summary card. Merged and removed requests are left out everywhere.
  GROUPS = {
    open:        %w[new],
    in_progress: ['open', 'pending reminder', 'pending action'],
    resolved:    %w[closed],
  }.freeze

  # GET /api/v1/wcl/my_requests
  def show
    tickets = Ticket.where(customer_id: current_user.id, state_id: listed_state_ids)
    by_type = tickets.joins(state: :state_type).group('ticket_state_types.name').count

    counts = GROUPS.transform_values { |types| types.sum { |type| by_type[type].to_i } }
    counts[:total] = by_type.values.sum

    render json: { counts: counts, recent: self.class.recent(tickets) }
  end

  # The latest requests as rows for a "Recent" table; also used by WclTeamStatsController.
  def self.recent(tickets)
    tickets.reorder(updated_at: :desc).limit(RECENT_LIMIT).includes(:group, :priority, state: :state_type).map do |ticket|
      {
        id:         ticket.id,
        number:     ticket.number,
        title:      ticket.title,
        group:      ticket.group&.name_last || ticket.group&.name,
        priority:   ticket.priority&.name,
        state:      ticket.state&.name,
        state_type: ticket.state&.state_type&.name,
        created_at: ticket.created_at,
        updated_at: ticket.updated_at,
      }
    end
  end

  private

  def listed_state_ids
    Ticket::State.joins(:state_type).where.not(ticket_state_types: { name: %w[merged removed] }).pluck(:id)
  end
end
