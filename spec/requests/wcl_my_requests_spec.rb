# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

# WCL customization: numbers and latest requests on the employee Overview page.
RSpec.describe 'WCL my requests', type: :request do
  let(:customer) { create(:customer) }

  context 'when a customer' do
    before do
      create(:ticket, customer: customer, state_name: 'new')
      create(:ticket, customer: customer, state_name: 'open')
      create(:ticket, customer: customer, state_name: 'pending reminder', pending_time: 1.day.from_now)
      create(:ticket, customer: customer, state_name: 'closed')
      create(:ticket, customer: customer, state_name: 'merged')
      create(:ticket, customer: create(:customer), state_name: 'new')

      authenticated_as(customer)
      get '/api/v1/wcl/my_requests', as: :json
    end

    it 'counts only their own requests, without merged ones' do
      expect(json_response['counts']).to eq('total' => 4, 'open' => 1, 'in_progress' => 2, 'resolved' => 1)
    end

    it 'lists their latest requests' do
      expect(json_response['recent'].pluck('state')).to contain_exactly('new', 'open', 'pending reminder', 'closed')
    end
  end

  context 'when an agent without the customer role' do
    before { authenticated_as(create(:agent)) }

    it 'is not allowed' do
      get '/api/v1/wcl/my_requests', as: :json

      expect(response).to have_http_status(:forbidden)
    end
  end
end
