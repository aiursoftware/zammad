# WCL customization: Admin > System > Search index (see WclSearchIndexController).
class WclSearchIndex extends App.ControllerSubContent
  @requiredPermission: 'admin.maintenance'
  header: __('Search index')
  events:
    'click .js-repair':  'repair'
    'click .js-refresh': 'refresh'

  LABELS =
    User:         __('People')
    Organization: __('Organizations')
    Ticket:       __('Tickets')

  constructor: ->
    super
    @status  = null
    @error   = null
    @loading = true
    @render()
    @fetch()

  release: =>
    @clearDelay('wcl_search_index_poll')

  fetch: =>
    @ajax(
      id:      'wcl_search_index'
      type:    'GET'
      url:     "#{@apiPath}/wcl/search_index"
      success: @load
      error:   (xhr) =>
        @loading = false
        @error   = xhr.responseJSON?.error || App.i18n.translateInline('The search index could not be checked.')
        @render()
    )

  load: (data) =>
    wasRunning = @status?.running
    @loading   = false
    @error     = null
    @status    = data
    @render()

    if wasRunning && !data.running
      @notify(type: 'success', msg: __('Missing records were added to the search index.'), removeAll: true)

    @clearDelay('wcl_search_index_poll')
    @delay(@fetch, 5000, 'wcl_search_index_poll') if data.running

  render: =>
    models = _.map(@status?.models || [], (model) ->
      _.extend({}, model, label: LABELS[model.name] || model.name)
    )
    missingTotal = _.reduce(models, ((sum, model) -> sum + (model.missing || 0)), 0)

    @html App.view('wcl_search_index/index')(
      loading:      @loading
      error:        @error
      status:       @status
      models:       models
      missingTotal: missingTotal
      lastRepair:   @status?.last_repair
    )

  refresh: (e) =>
    e.preventDefault()
    @loading = true
    @render()
    @fetch()

  repair: (e) =>
    e.preventDefault()
    @ajax(
      id:      'wcl_search_index_repair'
      type:    'POST'
      url:     "#{@apiPath}/wcl/search_index/repair"
      success: =>
        @status = _.extend({}, @status, running: true)
        @render()
        @delay(@fetch, 3000, 'wcl_search_index_poll')
    )

App.Config.set('WclSearchIndex', { prio: 3655, name: __('Search index'), parent: '#system', target: '#system/search_index', controller: WclSearchIndex, permission: ['admin.maintenance'] }, 'NavBarAdmin')
