# WCL customization: Reporting > Maintenance Report (see Wcl::MaintenanceReport).
class MaintenanceReport extends App.ControllerAppContent
  @requiredPermission: 'report'
  events:
    'submit .js-form':    'show'
    'click .js-refresh':  'show'
    'click .js-download': 'download'

  constructor: ->
    super
    @navupdate '#maintenance_report'
    @title __('Maintenance Report'), true
    @render()
    @show()

  # Zammad's own date picker and searchable dropdown, so the filters match the rest of the app.
  render: ->
    today = new Date()
    pad = (number) -> String(number).padStart(2, '0')
    iso = (date) -> "#{date.getFullYear()}-#{pad(date.getMonth() + 1)}-#{pad(date.getDate())}"
    groups = _.sortBy(App.Group.search(filter: { active: true }), (group) -> group.name.toLowerCase())
    maintenance = _.find(groups, (group) -> group.name is 'Maintenance')
    @html App.view('maintenance_report/index')(
      svg: App.WclEmployeeHome.svg
    )

    @$('.js-from').replaceWith App.UiElement.date.render(name: 'from', value: iso(new Date(today.getFullYear(), today.getMonth(), 1)))
    @$('.js-to').replaceWith App.UiElement.date.render(name: 'to', value: iso(today))

    options = [{ value: '', name: @t(__('All my groups')) }].concat(
      _.map(groups, (group) -> { value: String(group.id), name: group.name })
    )
    @$('.js-group').replaceWith App.UiElement.searchable_select.render(
      name:     'group_id'
      multiple: false
      null:     false
      options:  options
      value:    String(maintenance?.id or '')
      class:    'form-control--small'
    )

  query: ->
    timezone = App.Config.get('timezone_default')
    if !timezone
      try
        timezone = Intl.DateTimeFormat().resolvedOptions().timeZone
      catch
        timezone = ''
    query = $.param(
      from:     @$('[name="{date}from"]').val()
      to:       @$('[name="{date}to"]').val()
      timezone: timezone
    )
    groupId = @$('[name=group_id]').val()
    query += "&group_ids[]=#{encodeURIComponent(groupId)}" if groupId
    query

  show: (e) =>
    e?.preventDefault()
    @ajax(
      id:      'maintenance_report'
      type:    'GET'
      url:     "#{@apiPath}/wcl/reports/maintenance?#{@query()}"
      success: (data) =>
        @$('.js-result').removeClass('is-loading')
        @renderResult(data)
      error: =>
        @$('.js-result').removeClass('is-loading')
    )
    @$('.js-result').addClass('is-loading')

  # Under a day reads better in hours ("5 hours" rather than "0.2 days").
  formatDuration: (days) ->
    return '–' if !days?
    if days < 1
      hours = Math.max(1, Math.round(days * 24))
      return if hours is 1 then App.i18n.translatePlain('1 hour') else App.i18n.translatePlain('%s hours', hours)
    if days is 1 then App.i18n.translatePlain('1 day') else App.i18n.translatePlain('%s days', days)

  # Completion times: working days of the calendar (data.working_time), so nights, weekends and
  #   holidays don't count; under one working day they show as working hours. Without a calendar
  #   the server sends calendar days.
  formatWorkTime: (days) ->
    return @formatDuration(days) if !@workingTime
    return '–' if !days?
    if days < 1
      hours = Math.max(1, Math.round(days * @workingTime.hours_per_day))
      return if hours is 1 then App.i18n.translatePlain('1 working hour') else App.i18n.translatePlain('%s working hours', hours)
    if days is 1 then App.i18n.translatePlain('1 working day') else App.i18n.translatePlain('%s working days', days)

  formatDate: (iso) ->
    App.i18n.translateDate(iso)

  # plain text: the views escape it
  t: (text, args...) -> App.i18n.translatePlain(text, args...)

  # '(none)' and '(unassigned)' come from the server for empty values.
  displayName: (value) ->
    return { name: @t(__('Not set')), unset: true } if value is '(none)'
    return { name: @t(__('Unassigned')), unset: true } if value is '(unassigned)'
    { name: value }

  initials: (name) ->
    words = String(name || '').trim().split(/\s+/).filter((word) -> word)
    (words[0]?[0] || '').concat(words[1]?[0] || '').toUpperCase()

  percentOf: (value, total) ->
    return 0 if !total
    Math.round((value or 0) * 100 / total)

  averageText: (days) ->
    return if !days?
    @t(__('Avg. %s'), @formatWorkTime(days))

  # One breakdown panel: name (+ small second line), a bar, then numbers.
  panel: (options) ->
    _.extend({ rows: [], headers: [], empty: @t(__('Nothing in this period.')) }, options)

  renderResult: (data) ->
    @workingTime = data.working_time
    summary = data.summary or {}
    outcome = summary.outcome or { completed: 0, rejected: 0, open: 0 }
    total   = summary.submitted or 0
    pct     = (value) => @percentOf(value, total)

    flow = [
      { tone: 'green', label: @t(__('Completed')),  value: outcome.completed, percent: pct(outcome.completed) }
      { tone: 'red',   label: @t(__('Rejected')),   value: outcome.rejected,  percent: pct(outcome.rejected) }
      { tone: 'amber', label: @t(__('Still open')), value: outcome.open,      percent: pct(outcome.open) }
    ]
    chips = [
      @t(__('%s% completion rate'), pct(outcome.completed))
      @t(__('%s pending'), outcome.open)
      @t(__('%s rejections'), outcome.rejected)
    ]

    groups = if data.groups?.length then data.groups.join(', ') else @t(__('your groups'))
    from   = @formatDate(data.period.from)
    to     = @formatDate(data.period.to)
    lead = if total is 0
      App.i18n.translatePlain('No requests were submitted between %s and %s in %s.', from, to, groups)
    else if total is 1
      App.i18n.translatePlain('1 request submitted between %s and %s in %s.', from, to, groups)
    else
      App.i18n.translatePlain('%s requests submitted between %s and %s in %s.', total, from, to, groups)

    average = summary.average_days
    speed = if !average? then null
    else if average <= 2 then @t(__('Fast response'))
    else if average <= 7 then @t(__('On track'))
    else @t(__('Slow'))

    oldest = data.oldest_open
    kpis = [
      { tone: 'blue',   icon: 'inbox',    label: @t(__('Submitted')),       value: total, note: (if total is 1 then @t(__('Total request')) else @t(__('Total requests'))) }
      { tone: 'green',  icon: 'check',    label: @t(__('Completed')),       value: summary.completed or 0, note: @t(__('Closed in period')), badge: (@t(__('%s% closed'), pct(summary.completed)) if total) }
      { tone: 'red',    icon: 'shieldX',  label: @t(__('Rejected')),        value: summary.rejected or 0, note: (if summary.rejected then @t(__('%s% of requests'), pct(summary.rejected)) else @t(__('No rejections'))) }
      { tone: 'amber',  icon: 'clock',    label: @t(__('Outstanding now')), value: summary.outstanding_now or 0, note: @t(__('Open today, any date')), badge: (@t(__('All clear')) if !summary.outstanding_now) }
      { tone: 'cyan',   icon: 'timer',    label: @t(__('Avg. completion')), value: @formatWorkTime(average), note: (if @workingTime then @t(__('Submission to close, working days only')) else @t(__('Submission to close'))), badge: speed }
      { tone: 'purple', icon: 'calendar', label: @t(__('Oldest open')),     value: (if oldest then @formatDuration(Math.max(oldest.days_open, 1)) else '—'), note: (if oldest then "##{oldest.number} #{oldest.title}" else @t(__('No pending items'))), link: (if oldest then "#ticket/zoom/#{oldest.id}"), badge: (@t(__('None')) if !oldest) }
    ]

    breakdownRows = (rows) =>
      for row in (rows or [])
        _.extend(@displayName(row.name), {
          sub:     @averageText(row.average_days)
          bar:     pct(row.submitted)
          barText: "#{pct(row.submitted)}%"
          values:  [row.submitted, row.completed, row.still_open]
        })
    breakdownHeaders = [{ label: @t(__('Submitted')) }, { label: @t(__('Completed')) }, { label: @t(__('Still open')) }]

    completedByPeople = _.reduce(data.by_person or [], ((sum, row) -> sum + (row.completed or 0)), 0)
    personRows = for row in (data.by_person or [])
      name = @displayName(row.name)
      _.extend(name, {
        initials: (@initials(row.name) if !name.unset)
        sub:      @averageText(row.average_days)
        bar:      @percentOf(row.completed, completedByPeople)
        values:   [row.completed, row.open_now]
      })

    maxRepeat  = _.max(_.map(data.repeats or [], (row) -> row.count)) or 0
    repeatRows = for row in (data.repeats or [])
      _.extend(@displayName(row.location), {
        sub:    row.category
        bar:    @percentOf(row.count, maxRepeat)
        values: [row.count, row.still_open, row.tickets]
      })

    periodRows = (rows) =>
      max = _.max(_.map(rows or [], (row) -> row.submitted)) or 0
      for row in (rows or [])
        {
          name:   row.period
          sub:    @averageText(row.average_days)
          bar:    @percentOf(row.submitted, max)
          values: [row.submitted, row.completed]
        }
    periodHeaders = [{ label: @t(__('Submitted')) }, { label: @t(__('Completed')) }]

    panels =
      breakdown: [
        @panel(title: @t(__('By location')), icon: 'pin',  first: @t(__('Location')), rows: breakdownRows(data.by_location), headers: breakdownHeaders)
        @panel(title: @t(__('By category')), icon: 'tag',  first: @t(__('Category')), rows: breakdownRows(data.by_category), headers: breakdownHeaders)
        @panel(title: @t(__('By person')),   icon: 'user', first: @t(__('Person')),   rows: personRows, headers: [{ label: @t(__('Completed')) }, { label: @t(__('Open now')) }])
      ]
      repeats: @panel(
        title:     @t(__('Repeat issues'))
        icon:      'repeat'
        hint:      @t(__('The same category reported at the same location more than once.'))
        className: "wcl-rpt-panel--wide #{if repeatRows.length then 'wcl-rpt-panel--alert' else ''}"
        first:     @t(__('Location'))
        rows:      repeatRows
        headers:   [{ label: @t(__('Reported')) }, { label: @t(__('Still open')) }, { label: @t(__('Tickets')), text: true }]
        emptyState:
          title: @t(__('No repeat issues in this period'))
          text:  @t(__('All reported issues are unique; no recurring patterns found.'))
          chip:  @t(__('0 repeat issues'))
      )
      periods: [
        @panel(title: @t(__('By week')),  icon: 'calendar', first: @t(__('Week')),  rows: periodRows(data.by_week),  headers: periodHeaders)
        @panel(title: @t(__('By month')), icon: 'calendar', first: @t(__('Month')), rows: periodRows(data.by_month), headers: periodHeaders)
      ]

    @$('.js-result').html App.view('maintenance_report/result')(
      lead:      lead
      flow:      flow
      flowLabel: _.map(flow, (part) -> "#{part.label} #{part.value}").join(', ')
      chips:     chips
      kpis:      kpis
      panels:    panels
      svg:       App.WclEmployeeHome.svg
    )

  download: (e) =>
    e.preventDefault()
    window.location.href = "#{@apiPath}/wcl/reports/maintenance?#{@query()}&sheet=true"

App.Config.set('maintenance_report', MaintenanceReport, 'Routes')
App.Config.set('MaintenanceReport', { prio: 8100, parent: '', name: __('Maintenance Report'), translate: true, target: '#maintenance_report', icon: 'tools', permission: ['report'] }, 'NavBarRight')
