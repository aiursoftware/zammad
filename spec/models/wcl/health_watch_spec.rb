# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

# WCL customization: health watch with alerts for the admins.
RSpec.describe Wcl::HealthWatch, type: :model do
  let!(:admin) { create(:admin, email: 'it-admin@example.com') }
  let!(:agent) { create(:agent, email: 'agent@example.com') }
  let(:issues) { [] }

  before do
    Wcl::Setup.health_watch
    allow(described_class).to receive(:current_issues) { issues }
    allow(NotificationFactory::Mailer).to receive(:deliver)
  end

  context 'when a problem shows up once' do
    let(:issues) { ['Search index is missing 1 of 12 User records'] }

    it 'waits for the next check before alerting' do
      described_class.run!

      expect(NotificationFactory::Mailer).not_to have_received(:deliver)
    end
  end

  context 'when a problem is still there at the next check' do
    let(:issues) { ['Search index is missing 1 of 12 User records'] }

    before { 2.times { described_class.run! } }

    it 'emails the admins only', :aggregate_failures do
      expect(NotificationFactory::Mailer).to have_received(:deliver)
        .with(hash_including(recipient: admin, subject: include('1 system problem need')))
      expect(NotificationFactory::Mailer).not_to have_received(:deliver).with(hash_including(recipient: agent))
      expect(described_class.state['issues']).to eq(issues)
    end

    it 'does not email again when only a number in it changes' do
      allow(described_class).to receive(:current_issues).and_return(['Search index is missing 2 of 13 User records'])
      described_class.run!

      expect(NotificationFactory::Mailer).to have_received(:deliver).once
    end

    it 'reminds after 24 hours' do
      travel 25.hours
      described_class.run!

      expect(NotificationFactory::Mailer).to have_received(:deliver).twice
    end

    it 'says so once the problem is solved', :aggregate_failures do
      allow(described_class).to receive(:current_issues).and_return([])
      described_class.run!

      expect(NotificationFactory::Mailer).to have_received(:deliver)
        .with(hash_including(subject: include('All system problems are solved')))
      expect(described_class.state['issues']).to be_empty
    end
  end
end
