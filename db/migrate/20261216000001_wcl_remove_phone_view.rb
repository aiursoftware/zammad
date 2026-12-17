# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# WCL customization: Admin > System > Phone View was removed; drops its device list setting.
class WclRemovePhoneView < ActiveRecord::Migration[7.2]
  def up
    Setting.find_by(name: 'wcl_phone_view_devices')&.destroy
  end
end
