# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

# WCL customization: completion times in working days of the default calendar.
RSpec.describe Wcl::MaintenanceReport do
  let(:group) { create(:group) }
  let(:agent) { create(:agent, groups: [group]) }
  let(:zone)  { ActiveSupport::TimeZone['Europe/Berlin'] }

  # Friday 4 Dec 2026, 16:00 to Monday 7 Dec 2026, 10:00 (Berlin): 66 hours on the clock, but
  #   only Friday 16-17 and Monday 9-10 are business hours of a Mon-Fri 09:00-17:00 calendar.
  let(:created_at) { zone.local(2026, 12, 4, 16, 0) }
  let(:closed_at)  { zone.local(2026, 12, 7, 10, 0) }

  let(:report) { described_class.new(user: agent, from: Date.new(2026, 12, 1), to: Date.new(2026, 12, 31), timezone: 'Europe/Berlin') }

  def close_ticket(created_at, closed_at)
    ticket = create(:ticket, group: group, state: Ticket::State.find_by(name: 'closed'))
    ticket.update_columns(created_at: created_at, close_at: closed_at)
    ticket
  end

  context 'with a default calendar' do
    before do
      Calendar.destroy_all
      create(:calendar, timezone: 'Europe/Berlin', public_holiday_date: '2026-12-08')
      close_ticket(created_at, closed_at)
    end

    it 'counts business hours only, in working days of 8 hours' do
      expect(report.data[:summary][:average_days]).to eq(0.25)
    end

    it 'skips public holidays' do
      close_ticket(created_at, zone.local(2026, 12, 9, 10, 0)) # Tuesday 8 Dec is a holiday: 1 + 8 + 1 hours

      expect(report.data[:by_person].first[:average_days]).to eq((0.25 + 1.25) / 2)
    end

    it 'tells which calendar it used' do
      expect(report.data[:working_time]).to include(hours_per_day: 8.0)
    end
  end

  context 'without a calendar' do
    before do
      Calendar.destroy_all
      close_ticket(created_at, closed_at)
    end

    it 'falls back to calendar days' do
      expect(report.data).to include(working_time: nil, summary: include(average_days: 2.75))
    end
  end
end
