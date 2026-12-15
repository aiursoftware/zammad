class App.Dashboard extends App.Controller
  @include App.CluesShowable

  events:
    'click .tabs .tab': 'toggle'
    'click .js-intro': 'clues'

  constructor: ->
    super

    return if !@permissionCheck('ticket.agent')

    # rerender view, e. g. on language change
    @controllerBind('ui:rerender', =>
      return if !@authenticateCheck()
      @render()
    )

    @controllerBind('config_update_local', (data) => @configUpdated(data))

    # The task is started at boot for every agent, even with the dashboard turned off,
    #   so it is there to render once the dashboard gets turned on.
    return if !@Config.get('dashboard')

    @render()

    @mayBeClues()

  configUpdated: (data) ->
    return if !data.name.startsWith('dashboard')

    if data.name is 'dashboard'
      @updateNavMenu()

      if !data.value and @shown
        @navigate '#ticket/view', { hideCurrentLocationFromHistory: true }

    # These settings change which activities are listed, so the cached activity stream is outdated.
    App.SessionStorage.delete('activity_stream') if data.name in ['dashboard', 'dashboard_activity_stream', 'dashboard_activity_stream_own']
    @render()

  render: ->
    if !@Config.get('dashboard')
      @html('')
      return

    stats          = App.DashboardStats.anyVisibleToCurrentUser()
    activityStream = @Config.get('dashboard_activity_stream')
    # WCL customization: no "First Steps" tab (setup checklist); the dashboard is one screen.
    firstSteps     = false

    localEl = $( App.view('dashboard')(
      head:           __('Dashboard')
      isAdmin:        @permissionCheck('admin')
      stats:          stats
      activityStream: activityStream
      firstSteps:     firstSteps
      teamStats:      @teamStatsCards()
      quickActions:   @quickActions()
    ) )

    if stats
      new App.DashboardStats(
        el: localEl.find('.stat-widgets')
      )

    if activityStream
      new App.DashboardActivityStream(
        el:       localEl.find('.js-activityContent')
        filterEl: localEl.find('.js-activityFilter')
        limit:    25
      )

    if firstSteps
      new App.DashboardFirstSteps(
        el: localEl.find('.first-steps-widgets')
      )

    @html localEl
    @loadTeamStats()

  # WCL customization: team-wide counts above "My Stats" (WclTeamStatsController). Zammad's own
  #   widgets only count the tickets the agent owns.
  teamStatsCards: =>
    return if !@permissionCheck('ticket.agent')
    [
      { key: 'total',       label: __('Total tickets'), icon: 'layers' }
      { key: 'open',        label: __('Open'),          icon: 'folder' }
      { key: 'in_progress', label: __('In progress'),   icon: 'refresh' }
      { key: 'resolved',    label: __('Resolved'),      icon: 'check' }
    ]

  # WCL customization: the same Quick Actions card as the employee Overview, with agent destinations.
  quickActions: =>
    actions = [
      { link: '#ticket/create', icon: 'plus',   label: __('New Ticket') }
      { link: '#ticket/view',   icon: 'ticket', label: __('Ticket Overviews') }
      { link: '#search',        icon: 'search', label: __('Search') }
    ]
    if @permissionCheck('report')
      actions.push { link: '#maintenance_report', icon: 'file', label: __('Maintenance Report') }
    actions

  loadTeamStats: =>
    return if !@el.find('.js-wclTeamCount').length
    @ajax(
      id:   'wcl_team_stats'
      type: 'GET'
      url:  "#{@apiPath}/wcl/team_stats"
      success: (data) =>
        counts = data?.counts || {}
        total  = counts.total || 0
        @el.find('.js-wclTeamCount').each (_, el) ->
          $(el).text(counts[$(el).data('key')] || 0)
        @el.find('.js-wclTeamShare').each (_, el) ->
          key = $(el).data('key')
          if key is 'total'
            $(el).text(App.i18n.translateInline('Open and closed'))
          else
            percent = if total then Math.round((counts[key] || 0) * 100 / total) else 0
            $(el).text(App.i18n.translateInline('%s% of all tickets', percent))
        @el.find('.js-wclTeamRecent').html App.view('wcl_team_recent')(
          rows: App.WclEmployeeHome.rows(data?.recent)
        )
      error: =>
        @el.find('.js-wclTeamCount').text('–')
        @el.find('.js-wclTeamRecent').html App.view('wcl_team_recent')(failed: true, rows: [])
    )

  active: (state) =>
    return @shown if state is undefined
    @shown = state
    if state and @Config.get('dashboard')
      @mayBeClues()

  url: ->
    '#dashboard'

  show: (params) =>
    if @permissionCheck('ticket.agent') && !@Config.get('dashboard')
      @navigate '#ticket/view', { hideCurrentLocationFromHistory: true }
    else if @permissionCheck('ticket.agent')
      @title __('Dashboard')
      @navupdate '#dashboard'
    # in case of being only customer, redirect to the employee Overview page (WCL customization)
    else if @permissionCheck('ticket.customer')
      @navigate '#employee_home', { hideCurrentLocationFromHistory: true }
    # in case of being only admin, redirect to admin interface (show no empty white content page)
    else if @permissionCheck('admin')
      @navigate '#manage', { hideCurrentLocationFromHistory: true }
    # fallback for user who is neither admin nor customer
    else
      @navigate '#welcome', { hideCurrentLocationFromHistory: true }

  changed: ->
    false

  toggle: (e) =>
    @$('.tabs .tab').removeClass('active')
    $(e.target).addClass('active')
    target = $(e.target).data('area')
    @$('.tab-content').addClass('hidden')
    @$(".tab-content.#{target}").removeClass('hidden')

class DashboardRouter extends App.ControllerPermanent
  @requiredPermission: ['*']

  constructor: (params) ->
    super

    # check authentication
    @authenticateCheckRedirect()

    App.TaskManager.execute(
      key:        'Dashboard'
      controller: 'Dashboard'
      params:     {}
      show:       true
      persistent: true
    )

App.Config.set('dashboard', DashboardRouter, 'Routes')
App.Config.set('Dashboard', { controller: 'Dashboard', permission: ['*'] }, 'permanentTask')
App.Config.set('Dashboard', { prio: 100, parent: '', name: __('Dashboard'), target: '#dashboard', key: 'Dashboard', permission: ['ticket.agent'], setting: ['dashboard'], class: 'dashboard' }, 'NavBar')
