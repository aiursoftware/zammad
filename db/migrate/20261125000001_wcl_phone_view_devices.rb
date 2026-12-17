# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# WCL customization: used to add the device list of Admin > System > Phone View. Phone View was
#   removed again (see WclRemovePhoneView); kept so the migration history stays the same.
class WclPhoneViewDevices < ActiveRecord::Migration[7.2]
  def up; end
end
