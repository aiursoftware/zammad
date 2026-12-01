# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

# WCL customization: Admin > System > Search index.
RSpec.describe Wcl::SearchIndexHealth, searchindex: true do
  let!(:customer) { create(:customer) }

  before do
    searchindex_model_reload([User, Organization, Ticket])
  end

  def drop_from_index(user)
    SearchIndexBackend.remove('User', user.id)
    SearchIndexBackend.refresh
  end

  it 'finds nothing missing when the index is complete' do
    expect(described_class.status[:models]).to all(include(missing: 0))
  end

  it 'reports a person the search cannot find' do
    drop_from_index(customer)

    expect(described_class.missing_ids('User')).to eq([customer.id])
  end

  it 'adds missing people back to the index', :aggregate_failures do
    drop_from_index(customer)

    expect(described_class.repair!).to include('User' => 1)
    expect(described_class.missing_ids('User')).to be_empty
  end

  it 'leaves out the system user, which is never indexed' do
    expect(described_class.missing_ids('User')).not_to include(1)
  end

  it 'shows up in the health check' do
    drop_from_index(customer)

    expect(MonitoringHelper::HealthChecker::SearchIndex.new.check_health.issues)
      .to include(start_with('Search index is missing 1 of'))
  end
end
