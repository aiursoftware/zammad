# WCL customization: the employee Overview page - the first screen an employee (customer role,
#   no agent role) sees after signing in. A welcome banner with the main action, the counts of
#   their own requests, the latest requests and quick actions. Numbers come from
#   GET /api/v1/wcl/my_requests (WclMyRequestsController). Agents keep Zammad's dashboard.
class App.WclEmployeeHome extends App.ControllerAppContent
  @requiredPermission: 'ticket.customer'

  # state type => summary group and badge colour
  GROUP_BY_TYPE =
    'new':              'open'
    'open':             'in_progress'
    'pending reminder': 'in_progress'
    'pending action':   'in_progress'
    'closed':           'resolved'

  # Line icons (24px grid, drawn with the current text colour).
  ICONS =
    layers:  '<path d="m12 2 10 5-10 5L2 7z"/><path d="m2 17 10 5 10-5M2 12l10 5 10-5"/>'
    folder:  '<path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>'
    refresh: '<path d="M21 12a9 9 0 0 1-15.5 6.2L3 16M3 12a9 9 0 0 1 15.5-6.2L21 8"/><path d="M21 3v5h-5M3 21v-5h5"/>'
    check:   '<circle cx="12" cy="12" r="9"/><path d="m8 12 3 3 5-6"/>'
    plus:    '<rect x="3" y="3" width="18" height="18" rx="3"/><path d="M12 8v8M8 12h8"/>'
    ticket:  '<path d="M3 8a2 2 0 0 0 2-2h14a2 2 0 0 0 2 2v2a2 2 0 0 0 0 4v2a2 2 0 0 0-2 2H5a2 2 0 0 0-2-2v-2a2 2 0 0 0 0-4z"/><path d="M13 6v2M13 11v2M13 16v2"/>'
    book:    '<path d="M4 5a2 2 0 0 1 2-2h13v16H6a2 2 0 0 0-2 2z"/><path d="M4 19a2 2 0 0 1 2-2h13"/>'
    chevron: '<path d="m9 6 6 6-6 6"/>'
    arrow:   '<path d="M5 12h14M13 6l6 6-6 6"/>'
    info:    '<circle cx="12" cy="12" r="9"/><path d="M12 11v5M12 8h.01"/>'
    file:    '<path d="M14 3H6a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V9z"/><path d="M14 3v6h6M8 13h8M8 17h5"/>'
    clip:    '<path d="m21 11-8.6 8.6a5 5 0 0 1-7-7l8.5-8.6a3.3 3.3 0 0 1 4.7 4.7l-8.6 8.6a1.7 1.7 0 0 1-2.3-2.3l7.9-8"/>'
    clock:   '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>'
    tag:     '<path d="M3 12V4a1 1 0 0 1 1-1h8l9 9-9 9z"/><circle cx="7.5" cy="7.5" r="1.5"/>'
    pin:     '<path d="M12 22s7-6.2 7-12a7 7 0 0 0-14 0c0 5.8 7 12 7 12z"/><circle cx="12" cy="10" r="2.5"/>'
    edit:    '<path d="M4 20h4L19 9l-4-4L4 16z"/><path d="m14 6 4 4"/>'
    send:    '<path d="M22 2 11 13M22 2l-7 20-4-9-9-4z"/>'
    # used by the Maintenance Report too
    inbox:    '<path d="M22 12h-6l-2 3h-4l-2-3H2"/><path d="M5.5 5h13l3.5 7v6a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2v-6z"/>'
    shieldX:  '<path d="M12 3 4 6v6c0 5 3.5 8 8 9 4.5-1 8-4 8-9V6z"/><path d="m9.5 9.5 5 5M14.5 9.5l-5 5"/>'
    timer:    '<circle cx="12" cy="13" r="8"/><path d="M12 9v4l2 2M10 2h4"/>'
    calendar: '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4M16 3v4"/>'
    user:     '<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>'
    repeat:   '<path d="m17 2 4 4-4 4"/><path d="M3 11V9a3 3 0 0 1 3-3h15M7 22l-4-4 4-4"/><path d="M21 13v2a3 3 0 0 1-3 3H3"/>'
    search:   '<circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5"/>'
    chevronDown: '<path d="m6 9 6 6 6-6"/>'

  @svg: (name, cls = '') ->
    "<svg class=\"wcl-ico #{cls}\" viewBox=\"0 0 24 24\" aria-hidden=\"true\">#{ICONS[name] || ''}</svg>"

  # Second line of the user card in the menu: department, else organization, else email.
  @userSubtitle: ->
    user = App.User.current()
    return '' if !user
    department = user.department?.toString().trim()
    return department if department
    App.Organization.findNative(user.organization_id)?.displayName?() || user.email || ''

  @isEmployee: ->
    App.User.current()?.permission('ticket.customer') && !App.User.current()?.permission('ticket.agent')

  constructor: ->
    super

    @authenticateCheckRedirect()

    # agents have their own dashboard
    if !App.WclEmployeeHome.isEmployee()
      @navigate '#dashboard', { hideCurrentLocationFromHistory: true }
      return

    @title __('Overview')
    @navupdate '#employee_home'

    @render()
    @load()

    @controllerBind('ui:rerender', => @render())

  load: =>
    @ajax(
      id:    'wcl_my_requests'
      type:  'GET'
      url:   "#{@apiPath}/wcl/my_requests"
      success: (data) =>
        @data = data
        @render()
      error: =>
        @data = { failed: true }
        @render()
    )

  render: =>
    @navupdate '#employee_home'
    user = App.Session.get()
    @html App.view('wcl_employee_home')(
      firstname:    user?.firstname || user?.displayName?() || ''
      data:         @data
      loading:      !@data
      canCreate:    @Config.get('customer_ticket_create')
      cards:        @cards()
      recent:       @recentRows()
      links:        @helpLinks()
      svg:          App.WclEmployeeHome.svg
    )

  cards: =>
    counts = @data?.counts || {}
    [
      { key: 'total',       label: __('Total requests'), icon: 'layers',  count: counts.total }
      { key: 'open',        label: __('Open'),           icon: 'folder',  count: counts.open }
      { key: 'in_progress', label: __('In progress'),    icon: 'refresh', count: counts.in_progress }
      { key: 'resolved',    label: __('Resolved'),       icon: 'check',   count: counts.resolved }
    ]

  recentRows: =>
    App.WclEmployeeHome.rows(@data?.recent)

  # Rows for a "Recent" table from /wcl/my_requests or /wcl/team_stats (also the agent dashboard).
  @rows: (tickets) ->
    for ticket in (tickets || [])
      priority = (ticket.priority || '').replace(/^\d+\s+/, '')
      {
        id:       ticket.id
        number:   ticket.number
        title:    ticket.title
        group:    ticket.group
        priority: priority
        priorityKey: priority.toLowerCase()
        state:    ticket.state
        group_key: GROUP_BY_TYPE[ticket.state_type] || 'in_progress'
        updated_at: ticket.updated_at
      }

  # Links an admin added for the main navigation (Admin > Public Links), e.g. a user guide.
  helpLinks: ->
    App.PublicLink.search(filter: { screen: ['navigation'] }, sortBy: 'prio')

App.Config.set('employee_home', App.WclEmployeeHome, 'Routes')

# ---------- Navigation for employees: Overview, My Tickets, New Request ----------

isEmployee = (navigation) ->
  navigation.permissionCheck('ticket.customer') && !navigation.permissionCheck('ticket.agent')

App.Config.set('WclEmployeeHome', {
  prio: 50,
  parent: '',
  name: __('Overview'),
  target: '#employee_home',
  key: 'WclEmployeeHome',
  permission: isEmployee,
  class: 'dashboard'
}, 'NavBar')

# Zammad's "Overviews" entry stays as it is for agents; employees see it as "My Tickets".
App.Config.set('TicketOverview', { prio: 1000, parent: '', name: __('Overviews'), target: '#ticket/view', key: 'TicketOverview', permission: ['ticket.agent'], class: 'overviews' }, 'NavBar')
App.Config.set('WclMyTickets', {
  prio: 1000,
  parent: '',
  name: __('My Tickets'),
  target: '#ticket/view',
  key: 'TicketOverview',
  permission: isEmployee,
  class: 'overviews'
}, 'NavBar')

App.Config.set('WclNewRequest', {
  prio: 1100,
  parent: '',
  name: __('Create New Request'),
  target: '#customer_ticket_new',
  key: 'WclNewRequest',
  permission: isEmployee,
  setting: ['customer_ticket_create'],
  class: 'plus'
}, 'NavBar')
