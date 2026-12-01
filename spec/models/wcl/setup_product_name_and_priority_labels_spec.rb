# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

# WCL customization: one product name and priorities as words.
RSpec.describe Wcl::Setup, type: :model do
  describe '.product_name' do
    it 'replaces a Zammad default name' do
      Setting.set('product_name', 'Zammad Helpdesk')
      described_class.product_name

      expect(Setting.get('product_name')).to eq('WCL Support Desk')
    end

    it 'keeps a name an admin chose' do
      Setting.set('product_name', 'WCL Helpdesk Asia')
      described_class.product_name

      expect(Setting.get('product_name')).to eq('WCL Helpdesk Asia')
    end
  end

  describe '.priority_labels' do
    def target(source)
      Translation.find_by(locale: 'en-us', source: source)&.target
    end

    it 'shows the English priorities as words' do
      described_class.priority_labels

      expect(['1 low', '2 normal', '3 high', '4 urgent'].map { |source| target(source) })
        .to eq(%w[Low Normal High Urgent])
    end

    it 'keeps a label an admin already changed' do
      translation = Translation.find_or_initialize_by(locale: 'en-us', source: '2 normal')
      translation.update!(target: 'Standard', target_initial: translation.target_initial || '2 normal',
                          created_by_id: translation.created_by_id || 1, updated_by_id: 1)

      described_class.priority_labels

      expect(target('2 normal')).to eq('Standard')
    end

    it 'can run again' do
      2.times { described_class.priority_labels }

      expect(Translation.where(locale: 'en-us', source: '4 urgent').count).to eq(1)
    end
  end

  describe '.employee_wording' do
    it 'replaces the sign-in error with plain words' do
      described_class.employee_wording

      expect(Translation.translate('en-us', 'Login failed. Have you double-checked your credentials and completed the email verification step?'))
        .to start_with('Wrong email or password.')
    end
  end
end
