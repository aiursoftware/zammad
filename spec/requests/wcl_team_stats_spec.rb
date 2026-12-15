# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

# WCL customization: team-wide numbers on the agent dashboard.
RSpec.describe 'WCL team stats', type: :request do
  let(:group) { create(:group) }
  let(:agent) { create(:agent, groups: [group]) }

  context 'when an agent' do
    before do
      Ticket.destroy_all # the seeded welcome ticket is in a group every agent gets

      create(:ticket, group: group, state_name: 'new')
      create(:ticket, group: group, state_name: 'open', owner: agent)
      create(:ticket, group: group, state_name: 'pending reminder', pending_time: 1.day.from_now)
      create(:ticket, group: group, state_name: 'closed')
      create(:ticket, group: group, state_name: 'merged')

      authenticated_as(agent)
      get '/api/v1/wcl/team_stats', as: :json
    end

    it 'counts every ticket they may see, not only their own, without merged ones' do
      expect(json_response['counts']).to eq('total' => 4, 'open' => 1, 'in_progress' => 2, 'resolved' => 1)
    end

    it 'lists the latest of those tickets, without merged ones' do
      expect(json_response['recent'].pluck('state_type')).to contain_exactly('new', 'open', 'pending reminder', 'closed')
    end
  end

  context 'when a customer' do
    before { authenticated_as(create(:customer)) }

    it 'is not allowed' do
      get '/api/v1/wcl/team_stats', as: :json

      expect(response).to have_http_status(:forbidden)
    end
  end
end
