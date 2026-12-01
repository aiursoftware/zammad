# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# WCL customization: everything the HR app integration needs in Zammad's data, in one place.
# Safe to run again; each step only adds what is missing. It runs
#
# - on a fresh install, from the seeds (db/seeds/wcl.rb),
# - on an existing install, from the WclSetup migration,
# - by hand: `rails r 'Wcl::Setup.run'` (or `rake zammad:wcl:setup`).
#
# Left to the admin: the other groups (tick "Customers can create tickets here"), agents,
# Microsoft 365 login, and later the HR app's API token.
module Wcl::Setup # rubocop:disable Metrics/ModuleLength
  def self.run # rubocop:disable Metrics/AbcSize -- one line per setup step
    group_customer_selectable_attribute
    group_customer_selectable_label
    customer_priority
    ticket_assignees_attribute
    owners_core_workflow
    remove_departments
    Wcl::AttachmentRules.create_settings
    rejected_state
    customers_cannot_reject
    rejected_in_customer_overviews
    customers_no_state_on_create
    customers_no_state_on_edit
    agent_overview_columns
    urgent_priority
    settings
    open_requests_overview
    ticket_category
    retire_maintenance_type
    ticket_location
    location_free_text
    without_hr_app
    manager_role
    work_states
    manager_summary
    activity_stream_retention
    default_group
    ticket_target_date
    email_only_existing_users
    notifications_via_graph
    phone_view_devices
    public_messages_only
    product_name
    priority_labels
    employee_wording
    search_index_repair_schedule
    health_watch
    true
  end

  # Employees file tickets in Zammad itself for now (the HR app comes later), so the switch says
  # what it does there.
  GROUP_FLAG_DISPLAY = __('Customers can create tickets here')
  GROUP_FLAG_NOTE    = __('Employees can pick this group when they create a ticket (and later in the HR app). Switch off for teams tickets are only handed to (e.g. Dev, Network).')

  # The customer-selectable switch on groups (attribute hr_portal, see Group::CustomerSelectable).
  def self.group_customer_selectable_attribute
    return if ObjectManager::Attribute.exists?(object_lookup_id: ObjectLookup.by_name('Group'), name: 'hr_portal')

    ObjectManager::Attribute.add(
      force:         true,
      object:        'Group',
      name:          'hr_portal',
      display:       GROUP_FLAG_DISPLAY,
      data_type:     'boolean',
      data_option:   {
        null:       true,
        default:    true,
        note:       GROUP_FLAG_NOTE,
        item_class: 'formGroup--halfSize',
        options:    { true => 'yes', false => 'no' },
        translate:  false,
      },
      editable:      true,
      active:        true,
      screens:       {
        create: { '-all-' => { null: true } },
        edit:   { '-all-' => { null: true } },
        view:   { '-all-' => { shown: true } },
      },
      to_create:     true,
      to_migrate:    false,
      to_delete:     false,
      position:      1500,
      created_by_id: 1,
      updated_by_id: 1,
    )
    ObjectManager::Attribute.migration_execute

    # Existing groups keep their place: on if customers may already pick them (a blank setting
    # means every group).
    Group.reset_column_information
    selectable = Array(Setting.get('customer_ticket_create_group_ids')).compact_blank.map(&:to_s)
    Group.find_each do |group|
      group.update_column(:hr_portal, selectable.empty? || selectable.include?(group.id.to_s)) # rubocop:disable Rails/SkipsModelValidations
    end
  end

  # An install made while the switch was called "Show in HR app" gets the new wording.
  def self.group_customer_selectable_label
    attribute = ObjectManager::Attribute.get(object: 'Group', name: 'hr_portal')
    return if !attribute || (attribute.display == GROUP_FLAG_DISPLAY && attribute.data_option.with_indifferent_access[:note] == GROUP_FLAG_NOTE)

    attribute.update!(display: GROUP_FLAG_DISPLAY, data_option: attribute.data_option.merge(note: GROUP_FLAG_NOTE))
  end

  # Employees choose how urgent their ticket is (low, normal, high, urgent) when they create it.
  def self.customer_priority
    attribute = ObjectManager::Attribute.get(object: 'Ticket', name: 'priority_id')
    return if !attribute || attribute.screens.dig('create_middle', 'ticket.customer')

    screens = attribute.screens.deep_dup
    screens['create_middle'] ||= {}
    screens['create_middle']['ticket.customer'] = { 'null' => false, 'item_class' => 'column' }
    attribute.update!(screens: screens)
  end

  # "Owners" on tickets (see Ticket::Assignees).
  def self.ticket_assignees_attribute
    return if ObjectManager::Attribute.get(object: 'Ticket', name: 'assignees')

    ObjectManager::Attribute.add(
      force:         true,
      object:        'Ticket',
      name:          'assignees',
      display:       'Owners',
      # the searchable picker with tokens (a plain multiselect is a Ctrl+click list box)
      data_type:     'multi_tree_select',
      data_option:   {
        options:    User::AssigneeOptions.options,
        default:    [],
        null:       true,
        multiple:   true,
        translate:  false,
        nulloption: true,
        maxlength:  255,
        note:       __('Everyone working on the ticket. The first is its main owner ("My Assigned Tickets"); all of them are notified, and the others find it under "My Subscribed Tickets".'),
        permission: ['ticket.agent'],
      },
      editable:      true,
      active:        true,
      screens:       {
        create_middle: { 'ticket.agent' => { null: true, item_class: 'column' } },
        edit:          { 'ticket.agent' => { null: true } },
      },
      to_create:     true,
      to_migrate:    false,
      to_delete:     false,
      position:      30,
      created_by_id: 1,
      updated_by_id: 1,
    )
    ObjectManager::Attribute.migration_execute
    Ticket.reset_column_information
  end

  # "Owners" takes the place of the single "Owner" field on the ticket screens; the owner is
  # still kept, set from the first of the owners.
  def self.owners_core_workflow
    CoreWorkflow.create_if_not_exists(
      name:               'WCL: Owners instead of Owner',
      object:             'Ticket',
      condition_saved:    {},
      condition_selected: {},
      perform:            { 'ticket.owner_id' => { 'operator' => 'hide', 'hide' => 'true' } },
      active:             true,
      stop_after_match:   false,
      changeable:         true,
      priority:           500,
      created_by_id:      1,
      updated_by_id:      1,
    )
  end

  # No departments: the ticket's Department field is removed and the user's (a stock field) is
  # hidden, its values kept. Undoes the earlier departments list and dropdowns.
  def self.remove_departments
    overviews_without_department
    remove_ticket_department
    hide_user_department
  end

  def self.overviews_without_department
    Overview.find_each do |overview|
      view    = overview.view.to_h.deep_stringify_keys
      cleaned = view.transform_values { |columns| columns.is_a?(Array) ? columns - ['department'] : columns }
      changes = {}
      changes[:view]     = cleaned if cleaned != view
      changes[:group_by] = nil if overview.group_by == 'department'
      changes[:order]    = { by: 'created_at', direction: 'DESC' } if overview.order.to_h.stringify_keys['by'] == 'department'
      overview.update!(changes) if changes.any?
    end
  end

  def self.remove_ticket_department
    attribute = ObjectManager::Attribute.get(object: 'Ticket', name: 'department')
    return if !attribute

    # Still in a condition an admin set up: hidden instead, so the update doesn't stop on it.
    if ObjectManager::Attribute.attribute_used_by_references?('Ticket', 'department')
      attribute.update_columns(active: false, updated_at: Time.zone.now) # rubocop:disable Rails/SkipsModelValidations
      Rails.logger.warn "WCL: Ticket.department is hidden, not removed: it is used by #{ObjectManager::Attribute.attribute_used_by_references_humaniced('Ticket', 'department')}."
      return
    end

    ObjectManager::Attribute.remove(object: 'Ticket', name: 'department', force: true)
    ObjectManager::Attribute.migration_execute
    Ticket.reset_column_information
  end

  USER_DEPARTMENT_DATA_OPTION = { 'type' => 'text', 'maxlength' => 200, 'null' => true, 'item_class' => 'formGroup--halfSize' }.freeze

  # Back to the stock text field (it was a dropdown of the departments list), and hidden; an admin
  # can show it again in Admin > Objects. The data type can't be changed through the model.
  def self.hide_user_department
    attribute = ObjectManager::Attribute.get(object: 'User', name: 'department')
    return if !attribute || (!attribute.active && attribute.data_type == 'input')

    attribute.update_columns(data_type: 'input', data_option: USER_DEPARTMENT_DATA_OPTION, active: false, updated_at: Time.zone.now) # rubocop:disable Rails/SkipsModelValidations
  end

  # A closed state the HR app shows as "Rejected".
  def self.rejected_state
    Ticket::State.create_if_not_exists(
      name:              'rejected',
      state_type:        Ticket::StateType.find_by!(name: 'closed'),
      active:            true,
      ignore_escalation: true,
      default_create:    false,
      default_follow_up: false,
      note:              __('Request turned down (WCL). Shown to the employee as "Rejected" in the HR app.'),
      created_by_id:     1,
      updated_by_id:     1,
    )

    # Which states each screen offers is stored on the State field. Zammad refreshes it when a state
    # changes, but not before the system is set up, so on a fresh install (seeds) do it here.
    Ticket::State.update_state_field_configuration
  end

  # Only agents reject a request: the state is left out of the customer's state list (new ticket
  # and ticket view). A ticket already rejected still shows its state to the customer.
  def self.customers_cannot_reject
    rejected = Ticket::State.find_by(name: 'rejected')
    agent    = Permission.find_by(name: 'ticket.agent')
    return if !rejected || !agent

    CoreWorkflow.create_if_not_exists(
      name:               'WCL: Customers cannot set Rejected',
      object:             'Ticket',
      condition_saved:    {},
      condition_selected: { 'session.permission_ids' => { 'operator' => 'is not', 'value' => [agent.id.to_s] } },
      perform:            { 'ticket.state_id' => { 'operator' => 'remove_option', 'remove_option' => [rejected.id.to_s] } },
      active:             true,
      stop_after_match:   false,
      changeable:         true,
      priority:           510,
      created_by_id:      1,
      updated_by_id:      1,
    )
  end

  # A new ticket from an employee always starts as "new"; the State field on their create form
  # only offered "new" or "closed", so it is hidden there. They still see the state on the ticket.
  def self.customers_no_state_on_create
    agent = Permission.find_by(name: 'ticket.agent')
    return if !agent

    CoreWorkflow.create_if_not_exists(
      name:               'WCL: Customers do not pick the state of a new ticket',
      object:             'Ticket',
      preferences:        { 'screen' => ['create_middle'] },
      condition_saved:    {},
      condition_selected: { 'session.permission_ids' => { 'operator' => 'is not', 'value' => [agent.id.to_s] } },
      perform:            { 'ticket.state_id' => { 'operator' => 'hide', 'hide' => 'true' } },
      active:             true,
      stop_after_match:   false,
      changeable:         true,
      priority:           511,
      created_by_id:      1,
      updated_by_id:      1,
    )
  end

  # Employees follow the status the team sets; on an open request the state field was easy to
  # change by accident (desktop sidebar, mobile details).
  def self.customers_no_state_on_edit
    agent = Permission.find_by(name: 'ticket.agent')
    return if !agent

    CoreWorkflow.create_if_not_exists(
      name:               'WCL: Customers do not change the state of a ticket',
      object:             'Ticket',
      preferences:        { 'screen' => ['edit'] },
      condition_saved:    {},
      condition_selected: { 'session.permission_ids' => { 'operator' => 'is not', 'value' => [agent.id.to_s] } },
      perform:            { 'ticket.state_id' => { 'operator' => 'hide', 'hide' => 'true' } },
      active:             true,
      stop_after_match:   false,
      changeable:         true,
      priority:           512,
      created_by_id:      1,
      updated_by_id:      1,
    )
  end

  # Agents see at a glance what needs doing: the WCL team columns instead of Zammad's
  # title/customer/group/created. Only overviews still on Zammad's columns, so admin changes stay.
  ZAMMAD_AGENT_COLUMNS = %w[title customer group created_at].freeze
  AGENT_COLUMNS        = %w[number title customer group state priority updated_at].freeze

  def self.agent_overview_columns
    Overview.where(link: %w[my_assigned all_unassigned my_pending_reached]).find_each do |overview|
      next if overview.view['s'] != ZAMMAD_AGENT_COLUMNS

      overview.update!(view:  overview.view.merge('s' => AGENT_COLUMNS, 'd' => AGENT_COLUMNS),
                       order: { 'by' => 'updated_at', 'direction' => 'DESC' })
    end
  end

  # Every hour, puts records that are missing from the search index back (Wcl::SearchIndexHealth),
  # so a down background worker or a restore does not leave people unfindable for long.
  def self.search_index_repair_schedule
    Scheduler.create_if_not_exists(
      name:          __('Add missing records to the search index.'),
      method:        'Wcl::SearchIndexHealth.repair!',
      period:        1.hour,
      prio:          2,
      active:        true,
      created_by_id: 1,
      updated_by_id: 1,
    )
  end

  # Health check every 10 minutes with email and an in-app warning for admins (Wcl::HealthWatch).
  def self.health_watch
    Setting.create_if_not_exists(
      title:       __('Health watch state'),
      name:        Wcl::HealthWatch::STATE_SETTING,
      area:        'Core::WCL',
      description: __('Last result of the WCL health watch (problems, when they started). Written by the system.'),
      options:     {},
      state:       {},
      preferences: { permission: ['admin.maintenance'] },
      frontend:    false,
    )
    Scheduler.create_if_not_exists(
      name:          __('Check system health and alert the admins.'),
      method:        'Wcl::HealthWatch.run!',
      period:        10.minutes,
      prio:          2,
      active:        true,
      created_by_id: 1,
      updated_by_id: 1,
    )
  end

  # "4 urgent", above high, with its own colour (see the urgent-priority styles).
  def self.urgent_priority
    priority = Ticket::Priority.find_by(name: '4 urgent') || Ticket::Priority.new(name: '4 urgent')
    priority.update!(ui_icon: 'important', ui_color: 'urgent-priority', active: true, created_by_id: 1, updated_by_id: 1)
  end

  def self.settings
    Setting.set('ui_ticket_priority_icons', true)

    # 30 days without activity before a session ends.
    month = 30.days.to_i.to_s
    timeout = Setting.get('session_timeout')
    Setting.set('session_timeout', timeout.transform_values { month }) if timeout.is_a?(Hash)

    # HR creates the staff accounts, so no "Register" link on the sign-in pages.
    Setting.set('user_create_account', false)
  end

  # Every open HR-portal ticket, for agents; the HR app adds one per department.
  def self.open_requests_overview
    return if Overview.exists?(link: 'hr_portal_open')

    columns = %w[number title customer group state updated_at]
    states  = Ticket::State.where(name: ['new', 'open', 'pending reminder']).pluck(:id)
    Overview.create!(
      name:            __('HR portal – open requests'),
      link:            'hr_portal_open',
      prio:            1300,
      role_ids:        Role.with_permissions('ticket.agent').pluck(:id),
      condition:       {
        'ticket.state_id' => { 'operator' => 'is', 'value' => states },
        'ticket.tags'     => { 'operator' => 'contains all', 'value' => 'hr-portal' },
      },
      order:           { by: 'updated_at', direction: 'DESC' },
      view:            { d: columns, s: columns, m: columns, view_mode_default: 's' },
      group_by:        'group',
      group_direction: 'ASC',
      # Only tickets filed through the HR app are tagged; switched on when the HR app is connected.
      active:          false,
      created_by_id:   1,
      updated_by_id:   1,
    )
  end

  MAINTENANCE_GROUP = 'Maintenance'.freeze
  MAINTENANCE_CATEGORIES = [
    __('Warehouse maintenance'),
    __('Trucking / vehicle maintenance'),
    __('Office maintenance'),
    __('General facility repairs'),
    'Other',
  ].freeze

  # "Category" on tickets, listed by group: in Admin > Objects > Ticket > Category the first level
  # is a group's name and the entries under it are that group's categories. The ticket form only
  # offers the chosen group's categories (required when it has any, hidden when it has none), see
  # CoreWorkflow::Custom::WclTicketCategory. Starts with a Maintenance group and its categories.
  def self.ticket_category
    Group.find_by(name: MAINTENANCE_GROUP) || Group.create!(
      name: MAINTENANCE_GROUP, active: true, follow_up_possible: 'yes', created_by_id: 1, updated_by_id: 1
    )
    ticket_category_attribute
    category_flat_list
    Group::RenamesTicketCategories.add_category_entries(Group.where(active: true))
    CoreWorkflow.create_if_not_exists(
      name:               'WCL: Category follows the group',
      object:             'Ticket',
      condition_saved:    {},
      condition_selected: {},
      perform:            { 'custom.module' => { 'execute' => ['CoreWorkflow::Custom::WclTicketCategory'] } },
      active:             true,
      stop_after_match:   false,
      changeable:         false,
      priority:           520,
      created_by_id:      1,
      updated_by_id:      1,
    )
  end

  def self.ticket_category_attribute
    return if ObjectManager::Attribute.get(object: 'Ticket', name: 'category')

    maintenance = {
      'name'     => MAINTENANCE_GROUP,
      'value'    => MAINTENANCE_GROUP,
      'children' => MAINTENANCE_CATEGORIES.map { |name| { 'name' => name, 'value' => "#{MAINTENANCE_GROUP}::#{name}" } },
    }
    ObjectManager::Attribute.add(
      force:         true,
      object:        'Ticket',
      name:          'category',
      display:       __('Category'),
      data_type:     'tree_select',
      data_option:   {
        options:               [maintenance],
        # the form lists only the chosen group's categories, so show them without the group level
        flatten_single_branch: true,
        default:               '',
        null:                  true,
        nulloption:            true,
        multiple:              false,
        translate:             false,
        maxlength:             255,
        note:                  __('First level: the name of a group. Under it: the categories offered for that group.'),
      },
      editable:      true,
      active:        true,
      screens:       {
        create_middle: {
          'ticket.customer' => { shown: true, required: false, item_class: 'column' },
          'ticket.agent'    => { shown: true, required: false, item_class: 'column' },
        },
        edit:          {
          'ticket.customer' => { shown: true, required: false },
          'ticket.agent'    => { shown: true, required: false },
        },
      },
      to_create:     true,
      to_migrate:    false,
      to_delete:     false,
      position:      35,
      created_by_id: 1,
      updated_by_id: 1,
    )
    ObjectManager::Attribute.migration_execute
    Ticket.reset_column_information
  end

  LOCATION_DATA_OPTION = {
    'type'      => 'text',
    'maxlength' => 255,
    'null'      => true,
    'default'   => '',
    'note'      => __('Where is it? e.g. Warehouse A, Office 2nd floor, Truck 51C-12345'),
  }.freeze

  # shown/required: the format Admin > Objects saves, so editing the field there keeps it required.
  LOCATION_SCREENS = {
    'create_middle' => {
      'ticket.customer' => { 'shown' => true, 'required' => true, 'item_class' => 'column' },
      'ticket.agent'    => { 'shown' => true, 'required' => true, 'item_class' => 'column' },
    },
    'edit'          => {
      'ticket.customer' => { 'shown' => true, 'required' => false },
      'ticket.agent'    => { 'shown' => true, 'required' => false },
    },
  }.freeze

  # Where the request is about, typed freely; required on every new ticket.
  def self.ticket_location
    return if ObjectManager::Attribute.get(object: 'Ticket', name: 'location')

    ObjectManager::Attribute.add(
      force:         true,
      object:        'Ticket',
      name:          'location',
      display:       __('Location'),
      data_type:     'input',
      data_option:   LOCATION_DATA_OPTION.dup,
      editable:      true,
      active:        true,
      screens:       LOCATION_SCREENS.deep_dup,
      to_create:     true,
      to_migrate:    false,
      to_delete:     false,
      position:      34,
      created_by_id: 1,
      updated_by_id: 1,
    )
    ObjectManager::Attribute.migration_execute
    Ticket.reset_column_information
  end

  # An install that got Location as a dropdown: it becomes free text (same column), and tickets
  # keep the location's name instead of the option's key.
  def self.location_free_text
    attribute = ObjectManager::Attribute.get(object: 'Ticket', name: 'location')
    return if !attribute || attribute.data_type == 'input'

    names = option_names(attribute)
    names.each do |key, name|
      next if name.blank? || name.to_s == key

      Ticket.where(location: key).update_all(location: name.to_s) # rubocop:disable Rails/SkipsModelValidations
    end

    attribute.update_columns( # rubocop:disable Rails/SkipsModelValidations
      data_type:   'input',
      data_option: LOCATION_DATA_OPTION.dup,
      screens:     LOCATION_SCREENS.deep_dup,
      updated_at:  Time.zone.now,
    )
  end

  # An install that got the earlier "Maintenance type" field: its values move into Category
  # ("Maintenance::<type>") and the field and its rules are removed.
  def self.retire_maintenance_type
    attribute = ObjectManager::Attribute.get(object: 'Ticket', name: 'maintenance_type')
    return if !attribute

    # the keys the field was created with, in case its options were edited since
    names = { 'warehouse' => __('Warehouse maintenance'), 'vehicle' => __('Trucking / vehicle maintenance'),
              'office' => __('Office maintenance'), 'facility' => __('General facility repairs'), 'other' => 'Other' }
      .merge(option_names(attribute).compact_blank)
    Ticket.where.not(maintenance_type: [nil, '']).find_each do |ticket|
      next if ticket.category.present?

      name = names[ticket.maintenance_type.to_s].presence || ticket.maintenance_type
      ticket.update_columns(category: "#{MAINTENANCE_GROUP}::#{name}") # rubocop:disable Rails/SkipsModelValidations
    end

    CoreWorkflow.where(name: ['WCL: Maintenance type hidden', 'WCL: Maintenance type for Maintenance tickets']).destroy_all
    ObjectManager::Attribute.remove(object: 'Ticket', name: 'maintenance_type')
    ObjectManager::Attribute.migration_execute
    Ticket.reset_column_information
  end

  # Employees use Zammad itself for now; the HR app is connected later. Until then the HR app's
  # overview (empty without it) stays off. Once HR app tickets exist, it is left alone.
  def self.without_hr_app
    item = Tag::Item.find_by(name: 'hr-portal')
    return if item && Tag.exists?(tag_item_id: item.id)

    Overview.find_by(link: 'hr_portal_open')&.update!(active: false)
  end

  # { key => name } of a select's options, stored as a hash or (after editing in Admin > Objects)
  # as a list of { value:, name: }.
  def self.option_names(attribute)
    options = attribute.data_option['options']
    return options.to_h { |key, name| [key.to_s, name.to_s] } if options.is_a?(Hash)

    Array(options).to_h { |option| [option['value'].to_s, option['name'].to_s] }
  end

  # Installs whose Category was created before the form showed the group's categories directly.
  def self.category_flat_list
    attribute = ObjectManager::Attribute.get(object: 'Ticket', name: 'category')
    return if !attribute || attribute.data_option['flatten_single_branch']

    attribute.update!(data_option: attribute.data_option.merge('flatten_single_branch' => true))
  end

  MANAGER_ROLE = 'Manager'.freeze

  # A "Manager" role that tracks the agents' work: Reporting and overviews of each agent's open and
  # recently closed tickets. The role itself grants no group: each manager gets the groups they
  # oversee on their user (Admin > Users > the user > Group permissions: Read, Overview, Change),
  # and sees only those groups' tickets, in the overviews, search and Reporting alike. Users whose
  # only agent role is Manager aren't offered as owners (User::AssigneeOptions).
  def self.manager_role
    role = Role.find_by(name: MANAGER_ROLE) || Role.create!(
      name:              MANAGER_ROLE,
      note:              __('Tracks the work of the agents in the groups set on each manager (Admin > Users > Group permissions: Read, Overview, Change): Reporting and the "Team" overviews. Not offered as an owner unless the user is also an Agent.'),
      permissions:       Permission.where(name: %w[ticket.agent report user_preferences]),
      active:            true,
      default_at_signup: false,
      created_by_id:     1,
      updated_by_id:     1,
    )
    manager_overviews(role)
    User::AssigneeOptions.refresh
  end

  def self.manager_overviews(role)
    open    = Ticket::State.by_category_ids(:work_on_all)
    closed  = Ticket::State.where(state_type: Ticket::StateType.where(name: 'closed')).pluck(:id)
    columns = %w[number title customer group owner state priority updated_at]

    {
      'wcl_team_open'       => [__('Team: open tickets by agent'), 1200,
                                { 'ticket.state_id' => { 'operator' => 'is', 'value' => open } },
                                { by: 'updated_at', direction: 'DESC' }, 'owner'],
      'wcl_team_unassigned' => [__('Team: unassigned tickets'), 1210,
                                { 'ticket.state_id' => { 'operator' => 'is', 'value' => open },
                                  'ticket.owner_id' => { 'operator' => 'is', 'pre_condition' => 'not_set' } },
                                { by: 'created_at', direction: 'ASC' }, 'group'],
      'wcl_team_stale'      => [__('Team: no update for 3 days'), 1220,
                                { 'ticket.state_id'   => { 'operator' => 'is', 'value' => open },
                                  'ticket.updated_at' => { 'operator' => 'before (relative)', 'value' => 3, 'range' => 'day' } },
                                { by: 'updated_at', direction: 'ASC' }, 'owner'],
      'wcl_team_closed'     => [__('Team: closed in the last 7 days'), 1230,
                                { 'ticket.state_id' => { 'operator' => 'is', 'value' => closed },
                                  'ticket.close_at' => { 'operator' => 'within last (relative)', 'value' => 7, 'range' => 'day' } },
                                { by: 'close_at', direction: 'DESC' }, 'owner'],
    }.each do |link, (name, prio, condition, order, group_by)|
      next if Overview.exists?(link: link)

      Overview.create!(
        name: name, link: link, prio: prio, role_ids: [role.id], condition: condition, order: order,
        view: { d: columns, s: columns, m: columns, view_mode_default: 's' },
        group_by: group_by, group_direction: 'ASC', active: true, created_by_id: 1, updated_by_id: 1
      )
    end
  end

  # Work states between open and closed, for agents: "in progress" (being worked on) and "on hold"
  # (waiting, e.g. for parts; no escalation while on hold). Both are open states, so they count
  # as open work everywhere; Completed is the existing "closed".
  WORK_STATES = {
    'in progress' => [false, __('Being worked on (WCL).')],
    'on hold'     => [true,  __('Waiting, e.g. for parts or a supplier; does not escalate (WCL).')],
  }.freeze

  def self.work_states
    open_type = Ticket::StateType.find_by!(name: 'open')
    WORK_STATES.each do |name, (ignore_escalation, note)|
      next if Ticket::State.exists?(name: name)

      Ticket::State.create!(
        name: name, state_type: open_type, active: true, ignore_escalation: ignore_escalation,
        default_create: false, default_follow_up: false, note: note, created_by_id: 1, updated_by_id: 1
      )
    end
    Ticket::State.update_state_field_configuration

    ids = Ticket::State.where(name: WORK_STATES.keys).pluck(:id)
    work_states_in_open_overviews(ids)
    customers_cannot_set_work_states(ids)
  end

  # Overviews keep the state ids they list: every overview listing "open" tickets also lists the
  # work states, so tickets in progress or on hold don't drop out of "Open", "My assigned", ...
  def self.work_states_in_open_overviews(ids)
    open = Ticket::State.find_by(name: 'open')&.id.to_s
    Overview.find_each do |overview|
      condition = overview.condition.deep_dup
      rule      = condition['ticket.state_id']
      next if !rule.is_a?(Hash) || rule['operator'] != 'is'

      values = Array(rule['value']).map(&:to_s)
      next if values.exclude?(open)

      missing = ids.map(&:to_s) - values
      next if missing.empty?

      rule['value'] = Array(rule['value']) + missing.map { |id| rule['value'].first.is_a?(Integer) ? id.to_i : id }
      overview.update!(condition: condition)
    end
  end

  # The employee's own lists (My Tickets, My Organization Tickets) also show rejected requests, so a
  #   request doesn't disappear for them once it is turned down.
  CUSTOMER_OVERVIEW_LINKS = %w[my_tickets my_organization_tickets].freeze

  def self.rejected_in_customer_overviews
    rejected = Ticket::State.find_by(name: 'rejected')
    return if !rejected

    Overview.where(link: CUSTOMER_OVERVIEW_LINKS).find_each do |overview|
      condition = overview.condition.deep_dup
      rule      = condition['ticket.state_id']
      next if !rule.is_a?(Hash) || rule['operator'] != 'is'

      values = Array(rule['value'])
      next if values.map(&:to_s).include?(rejected.id.to_s)

      rule['value'] = values + [values.first.is_a?(String) ? rejected.id.to_s : rejected.id]
      overview.update!(condition: condition)
    end
  end

  # Like Rejected, only agents move a ticket to In Progress or On Hold.
  def self.customers_cannot_set_work_states(ids)
    agent = Permission.find_by(name: 'ticket.agent')
    return if !agent || ids.empty?

    CoreWorkflow.create_if_not_exists(
      name:               'WCL: Customers cannot set In Progress or On Hold',
      object:             'Ticket',
      condition_saved:    {},
      condition_selected: { 'session.permission_ids' => { 'operator' => 'is not', 'value' => [agent.id.to_s] } },
      perform:            { 'ticket.state_id' => { 'operator' => 'remove_option', 'remove_option' => ids.map(&:to_s) } },
      active:             true,
      stop_after_match:   false,
      changeable:         true,
      priority:           512,
      created_by_id:      1,
      updated_by_id:      1,
    )
  end

  # The weekly summary email to managers (Wcl::ManagerSummary): a switch in Admin > Settings >
  # Ticket > Base, and a scheduler job that sends it on Monday at 07:00 (system time zone).
  def self.manager_summary
    Setting.create_if_not_exists(
      title:       __('Weekly summary email to managers'),
      name:        Wcl::ManagerSummary::SETTING,
      area:        'Ticket::Base',
      description: __("Every Monday at 07:00, send each user with the Manager role a summary of last week's tickets for their groups, with the Excel report attached."),
      options:     { form: [{ display: '', null: true, name: Wcl::ManagerSummary::SETTING, tag: 'boolean', options: { true => 'yes', false => 'no' } }] },
      preferences: { prio: 2000, permission: ['admin.ticket'] },
      state:       true,
      frontend:    false,
    )

    scheduler = Scheduler.find_or_initialize_by(method: 'Wcl::ManagerSummary.deliver_all')
    scheduler.update!(
      name:          'WCL: weekly summary to managers',
      period:        1.hour,
      prio:          3,
      active:        true,
      timeplan:      { 'days' => { 'Mon' => true }, 'hours' => { '7' => true }, 'minutes' => { '0' => true } },
      updated_by_id: 1,
      created_by_id: scheduler.created_by_id || 1,
    )
  end

  DEFAULT_GROUP_NOTE = __('New tickets start in this group (for everyone who may create tickets in it). Only one group can be the default.')

  # "Default for new tickets" on groups and the form rule that preselects it
  #   (see Group::DefaultForNewTickets and CoreWorkflow::Custom::WclDefaultGroup).
  def self.default_group
    if !ObjectManager::Attribute.exists?(object_lookup_id: ObjectLookup.by_name('Group'), name: Group::DefaultForNewTickets::ATTRIBUTE)
      ObjectManager::Attribute.add(
        force:         true,
        object:        'Group',
        name:          Group::DefaultForNewTickets::ATTRIBUTE,
        display:       __('Default for new tickets'),
        data_type:     'boolean',
        data_option:   {
          null:       true,
          default:    false,
          note:       DEFAULT_GROUP_NOTE,
          item_class: 'formGroup--halfSize',
          options:    { true => 'yes', false => 'no' },
          translate:  true,
        },
        editable:      true,
        active:        true,
        screens:       {
          create: { '-all-' => { null: true } },
          edit:   { '-all-' => { null: true } },
          view:   { '-all-' => { shown: true } },
        },
        to_create:     true,
        to_migrate:    false,
        to_delete:     false,
        position:      1510,
        created_by_id: 1,
        updated_by_id: 1,
      )
      ObjectManager::Attribute.migration_execute
      Group.reset_column_information
    end

    CoreWorkflow.create_if_not_exists(
      name:               'WCL: New tickets start in the default group',
      object:             'Ticket',
      condition_saved:    {},
      condition_selected: {},
      perform:            { 'custom.module' => { 'execute' => ['CoreWorkflow::Custom::WclDefaultGroup'] } },
      active:             true,
      stop_after_match:   false,
      changeable:         false,
      priority:           510,
      created_by_id:      1,
      updated_by_id:      1,
    )
  end

  # How long the dashboard Activity Stream keeps its entries (Admin > Dashboard > "Keep activities
  #   for"); the daily "Delete old activity stream entries." job reads it (see ActivityStream.cleanup).
  def self.activity_stream_retention
    Setting.create_if_not_exists(
      title:       __('Keep activities for'),
      name:        ActivityStream::RETENTION_SETTING,
      area:        'Dashboard::Base',
      description: __('Number of days the activity stream keeps its entries. Older entries are deleted once a day.'),
      options:     {},
      preferences: { authentication: true, permission: ['admin.dashboard'] },
      state:       90,
      frontend:    true,
    )
  end

  # When the requester needs the work done by; optional, set on the new-ticket form by whoever
  #   creates the ticket (employee or agent), and changeable later in the ticket sidebar.
  def self.ticket_target_date
    return if ObjectManager::Attribute.get(object: 'Ticket', name: 'target_date')

    ObjectManager::Attribute.add(
      force:         true,
      object:        'Ticket',
      name:          'target_date',
      display:       __('Target date'),
      data_type:     'date',
      data_option:   { diff: nil, null: true, note: __('When this needs to be done by (optional).') },
      editable:      true,
      active:        true,
      screens:       {
        create_middle: {
          'ticket.customer' => { 'shown' => true, 'required' => false, 'item_class' => 'column' },
          'ticket.agent'    => { 'shown' => true, 'required' => false, 'item_class' => 'column' },
        },
        edit:          {
          'ticket.customer' => { 'shown' => true, 'required' => false },
          'ticket.agent'    => { 'shown' => true, 'required' => false },
        },
      },
      to_create:     true,
      to_migrate:    false,
      to_delete:     false,
      position:      35,
      created_by_id: 1,
      updated_by_id: 1,
    )
    ObjectManager::Attribute.migration_execute
    Ticket.reset_column_information
  end

  # Admin > Channels > Email > Settings > "Accept email only from existing users", and the
  #   postmaster filter that drops the rest (see Wcl::UnknownEmailSenders). Off by default so the
  #   stock email specs keep working; the WclEmailOnlyExistingUsers migration switches it on.
  def self.email_only_existing_users
    Setting.create_if_not_exists(
      title:       __('Accept email only from existing users'),
      name:        Wcl::UnknownEmailSenders::SETTING,
      area:        'Email::Base',
      description: __('Email from senders without a user account is dropped, and addresses in To/Cc are not added as users. Create the user first to let them email in.'),
      options:     {
        form: [
          {
            display: '',
            null:    true,
            name:    Wcl::UnknownEmailSenders::SETTING,
            tag:     'boolean',
            options: { true => 'yes', false => 'no' },
          },
        ],
      },
      state:       false,
      preferences: {
        permission: ['admin.channel_email', 'admin.channel_google', 'admin.channel_microsoft365', 'admin.channel_microsoft_graph'],
      },
      frontend:    false,
    )
    Setting.create_if_not_exists(
      title:       __('Blocked email addresses'),
      name:        Wcl::UnknownEmailSenders::BLOCKED_SETTING,
      area:        'Email::Base',
      description: __('Email from these addresses is always dropped, one address per line. Deleting a user can add their address here; remove a line to unblock it.'),
      options:     {
        form: [
          {
            display: '',
            null:    true,
            name:    Wcl::UnknownEmailSenders::BLOCKED_SETTING,
            tag:     'textarea',
          },
        ],
      },
      state:       '',
      preferences: {
        permission: ['admin.channel_email', 'admin.channel_google', 'admin.channel_microsoft365', 'admin.channel_microsoft_graph'],
      },
      frontend:    false,
    )
    Setting.create_if_not_exists(
      title:       __('Defines postmaster filter.'),
      name:        Wcl::UnknownEmailSenders::FILTER,
      area:        'Postmaster::PreFilter',
      description: __('Defines postmaster filter to drop email from senders without a user account.'),
      options:     {},
      state:       'Channel::Filter::WclBlockUnknownSenders',
      frontend:    false,
    )
  end

  # Admin > Channels > Email > Settings > "Send notifications through Microsoft 365 Graph" (see
  #   Wcl::GraphNotifications). Off by default so the stock notification specs keep working; the
  #   WclNotificationsViaGraph migration switches it on.
  def self.notifications_via_graph
    Setting.create_if_not_exists(
      title:       __('Send notifications through Microsoft 365 Graph'),
      name:        Wcl::GraphNotifications::SETTING,
      area:        'Email::Base',
      description: __('Agent notifications, invitations and password resets are sent through the Microsoft 365 Graph email account instead of the SMTP notification account. Falls back to the notification account when there is no active Graph account.'),
      options:     {
        form: [
          {
            display: '',
            null:    true,
            name:    Wcl::GraphNotifications::SETTING,
            tag:     'boolean',
            options: { true => 'yes', false => 'no' },
          },
        ],
      },
      state:       false,
      preferences: {
        permission: ['admin.channel_email', 'admin.channel_google', 'admin.channel_microsoft365', 'admin.channel_microsoft_graph'],
      },
      frontend:    false,
    )
  end

  # The phones listed on Admin > System > Phone View (WclPhoneView), where admins preview the mobile
  #   app at each phone's screen size; admins add and remove devices there.
  #   Sizes are the screen in CSS pixels (portrait), as browsers report them.
  PHONE_VIEW_DEVICES = [
    # Samsung Galaxy S
    [__('Samsung Galaxy S23 Ultra'), 384, 824],
    [__('Samsung Galaxy S24 Ultra'), 384, 824],
    [__('Samsung Galaxy S24'), 360, 780],
    [__('Samsung Galaxy S23'), 360, 780],
    [__('Samsung Galaxy S22 Ultra'), 384, 854],
    [__('Samsung Galaxy S22'), 360, 780],
    [__('Samsung Galaxy S21 Ultra'), 384, 854],
    [__('Samsung Galaxy S21'), 360, 800],
    [__('Samsung Galaxy S20 Ultra'), 412, 915],
    [__('Samsung Galaxy S20'), 360, 800],
    [__('Samsung Galaxy S10+'), 412, 869],
    [__('Samsung Galaxy S10'), 360, 760],
    [__('Samsung Galaxy S9+'), 412, 846],
    [__('Samsung Galaxy S9'), 360, 740],
    [__('Samsung Galaxy S8+'), 360, 740],
    [__('Samsung Galaxy S8'), 360, 740],
    [__('Samsung Galaxy S7'), 360, 640],
    [__('Samsung Galaxy S6'), 360, 640],
    [__('Samsung Galaxy S5'), 360, 640],
    [__('Samsung Galaxy S4'), 360, 640],
    [__('Samsung Galaxy S3'), 360, 640],
    # Samsung Galaxy Note
    [__('Samsung Galaxy Note 20 Ultra'), 412, 883],
    [__('Samsung Galaxy Note 10+'), 412, 869],
    [__('Samsung Galaxy Note 9'), 414, 846],
    [__('Samsung Galaxy Note 8'), 414, 846],
    [__('Samsung Galaxy Note 3'), 360, 640],
    [__('Samsung Galaxy Note II'), 360, 640],
    # Samsung Galaxy A / J
    [__('Samsung Galaxy A54'), 412, 915],
    [__('Samsung Galaxy A53'), 412, 915],
    [__('Samsung Galaxy A52'), 412, 915],
    [__('Samsung Galaxy A51 / A71'), 412, 914],
    [__('Samsung Galaxy A32'), 412, 915],
    [__('Samsung Galaxy A12'), 360, 800],
    [__('Samsung Galaxy A10'), 360, 760],
    [__('Samsung Galaxy J7'), 360, 640],
    [__('Samsung Galaxy J5'), 360, 640],
    # Samsung foldables
    [__('Samsung Galaxy Z Fold 5 (folded)'), 344, 882],
    [__('Samsung Galaxy Z Fold 5 (open)'), 690, 829],
    [__('Samsung Galaxy Z Flip 5'), 412, 1004],
    # Apple iPhone
    ['iPhone 16 Pro Max', 440, 956],
    ['iPhone 16 Pro', 402, 874],
    ['iPhone 16 Plus / 15 Plus / 15 Pro Max / 14 Pro Max', 430, 932],
    ['iPhone 16 / 15 / 15 Pro / 14 Pro', 393, 852],
    ['iPhone 14 Plus / 13 Pro Max / 12 Pro Max', 428, 926],
    ['iPhone 14 / 13 / 13 Pro / 12 / 12 Pro', 390, 844],
    ['iPhone 13 mini / 12 mini', 375, 812],
    ['iPhone 11 Pro Max / XS Max', 414, 896],
    ['iPhone 11 / XR', 414, 896],
    ['iPhone 11 Pro / XS / X', 375, 812],
    ['iPhone 8 Plus / 7 Plus / 6s Plus / 6 Plus', 414, 736],
    ['iPhone 8 / 7 / 6s / 6', 375, 667],
    ['iPhone SE (2nd and 3rd gen)', 375, 667],
    ['iPhone SE (1st gen) / 5s / 5', 320, 568],
    ['iPhone 4s / 4', 320, 480],
    # Google
    [__('Google Pixel 8 Pro'), 448, 998],
    [__('Google Pixel 8'), 412, 915],
    [__('Google Pixel 7'), 412, 915],
    [__('Google Pixel 6'), 412, 915],
    [__('Google Pixel 5'), 393, 851],
    [__('Google Pixel 4'), 353, 745],
    [__('Google Pixel 3 XL'), 412, 846],
    [__('Google Pixel 3'), 393, 786],
    [__('Google Pixel 2 XL'), 411, 823],
    [__('Google Pixel 2'), 411, 731],
    [__('Google Nexus 6P / 6'), 412, 732],
    [__('Google Nexus 5X'), 412, 732],
    [__('Google Nexus 5'), 360, 640],
    [__('Google Nexus 4'), 384, 640],
    # Other Android
    [__('Xiaomi Redmi Note 13'), 393, 873],
    [__('Xiaomi Redmi Note 9 / 8'), 393, 851],
    ['OPPO A-series (typical)', 360, 800],
    [__('Motorola Moto G Power'), 412, 823],
    [__('Motorola Moto G4'), 360, 640],
    [__('LG G5'), 360, 640],
    [__('Huawei P30'), 360, 780],
    [__('Microsoft Surface Duo'), 540, 720],
    # Tablets
    ['iPad mini', 744, 1133],
    ['iPad (10th gen)', 820, 1180],
    ['iPad Air', 820, 1180],
    ['iPad (older, 9.7")', 768, 1024],
    ['iPad Pro 11"', 834, 1194],
    ['iPad Pro 12.9"', 1024, 1366],
    [__('Samsung Galaxy Tab S7'), 800, 1280],
    [__('Amazon Kindle Fire HDX'), 800, 1280],
  ].map { |name, width, height| { 'name' => name, 'width' => width, 'height' => height }.freeze }.freeze

  #   The list goes into the current value only: the initial value (settings.state_initial) is limited
  #   to 2000 characters, which the full list exceeds.
  def self.phone_view_devices
    setting = Setting.create_if_not_exists(
      title:       __('Phone view devices'),
      name:        'wcl_phone_view_devices',
      area:        'Wcl::PhoneView',
      description: __('The devices offered on Admin > System > Phone View.'),
      options:     {},
      preferences: { authentication: true, permission: ['admin.maintenance'] },
      state:       [],
      frontend:    true,
    )
    return if Array(setting.state_current.to_h.with_indifferent_access[:value]).any?

    Setting.set('wcl_phone_view_devices', PHONE_VIEW_DEVICES.map(&:dup))
  end

  # Admin > Settings > Ticket > "Note - public messages only" (see Ticket::Article::WclPublicOnly).
  #   Off by default so the stock specs keep their internal notes; the WclPublicMessagesOnly
  #   migration switches it on.
  def self.public_messages_only
    Setting.create_if_not_exists(
      title:       __('Note - public messages only'),
      name:        Ticket::Article::WclPublicOnly::SETTING,
      area:        'UI::TicketZoom',
      description: __('Messages written in the ticket are always public (sent to the customer). Internal notes and switching a message between internal and public are turned off.'),
      options:     {
        form: [
          {
            display:   '',
            null:      true,
            name:      Ticket::Article::WclPublicOnly::SETTING,
            tag:       'boolean',
            translate: true,
            options:   { true => 'yes', false => 'no' },
          },
        ],
      },
      state:       false,
      preferences: { prio: 101, permission: ['admin.ui'] },
      frontend:    true,
    )
    Setting.create_if_not_exists(
      title:       __('Note - hide message type picker'),
      name:        'wcl_hide_article_type_picker',
      area:        'UI::TicketZoom',
      description: __('Hides the Note / Phone / Email icons in the reply box, so every reply is a note. Replying to an email with its Reply action still answers by email.'),
      options:     {
        form: [
          {
            display:   '',
            null:      true,
            name:      'wcl_hide_article_type_picker',
            tag:       'boolean',
            translate: true,
            options:   { true => 'yes', false => 'no' },
          },
        ],
      },
      state:       false,
      preferences: { prio: 102, permission: ['admin.ui'] },
      frontend:    true,
    )
  end

  PRODUCT_NAME = 'WCL Support Desk'.freeze

  # One name on every screen (sign-in, browser tab, emails). Only replaces Zammad's own defaults,
  # so a name an admin chose stays.
  def self.product_name
    return if !Setting.get('product_name').to_s.start_with?('Zammad')

    Setting.set('product_name', PRODUCT_NAME)
  end

  # Priorities show as words. The names stay "2 normal" etc., because code and imports look them
  # up by name; only the English display text is changed (Admin > System > Translations).
  PRIORITY_LABELS = {
    '1 low'    => 'Low',
    '2 normal' => 'Normal',
    '3 high'   => 'High',
    '4 urgent' => 'Urgent',
  }.freeze

  def self.priority_labels
    override_english(PRIORITY_LABELS)
  end

  # Plain wording for employees where Zammad's own text is jargon (Admin > System > Translations).
  EMPLOYEE_WORDING = {
    'Login failed. Have you double-checked your credentials and completed the email verification step?' =>
      __('Wrong email or password. Check them and try again, or use "Forgot password?".'),
    'The way to communicate with us is this thing called "ticket".'                                     =>
      __('Tell us what you need help with. The team replies here and by email.'),
    'Here you can create one.'                                                                           =>
      __('It only takes a minute.'),
  }.freeze

  def self.employee_wording
    override_english(EMPLOYEE_WORDING)
  end

  # Sets the English text for each source string, unless an admin already changed it.
  def self.override_english(texts)
    texts.each do |source, text|
      translation = Translation.find_or_initialize_by(locale: 'en-us', source: source)
      next if translation.persisted? && translation.target.present? && translation.target != source

      if translation.new_record?
        translation.is_synchronized_from_codebase = false
        translation.created_by_id = 1
      end
      translation.updated_by_id = 1
      translation.target_initial ||= source
      translation.target = text
      translation.save!
    end
  end
end
