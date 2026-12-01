# WCL customization: a warning in the corner for admins (full "admin" permission, as the emails) while the health
#   watch reports problems (see Wcl::HealthWatch / WclHealthController). It reads the stored result
#   of the last check, every 5 minutes, and disappears when the problems are solved.
class WclHealthAlert extends App.Controller
  POLL_MS = 5 * 60 * 1000
  HIDE_KEY = 'wcl-health-alert-hidden'

  constructor: ->
    super
    @controllerBind('auth', @restart)
    @restart()

  restart: =>
    @clearInterval('wcl_health_alert')
    @remove()
    return if !@canSee()

    @fetch()
    @interval(@fetch, POLL_MS, 'wcl_health_alert')

  canSee: ->
    !!App.Session.get('id') && !!App.User.current()?.permission('admin')

  fetch: =>
    return @remove() if !@canSee()

    @ajax(
      id:    'wcl_health_alert'
      type:  'GET'
      url:   "#{@apiPath}/wcl/health"
      success: (data) => @show(data.issues || [], data.since)
    )

  # Hiding lasts until the list of problems changes.
  signature: (issues) ->
    issues.join('|')

  show: (issues, since) =>
    @remove()
    return if _.isEmpty(issues)
    return if App.LocalStorage.get(HIDE_KEY) is @signature(issues)

    @issues = issues
    title = if issues.length is 1
      App.i18n.translateInline('1 system problem needs attention')
    else
      App.i18n.translateInline('%s system problems need attention', issues.length)

    @alertEl = $(App.view('wcl_health_alert')(
      title:  title
      issues: issues.slice(0, 3)
      more:   Math.max(issues.length - 3, 0)
      since:  since
    ))
    @alertEl.on('click', '.js-hide', @hide)
    @alertEl.on('click', '.js-open', => @navigate('#system/monitoring'))
    $('body').append(@alertEl)

  hide: (e) =>
    e.preventDefault()
    App.LocalStorage.set(HIDE_KEY, @signature(@issues || []))
    @remove()

  remove: =>
    @alertEl?.remove()
    @alertEl = null

App.Config.set('wcl_health_alert', WclHealthAlert, 'Plugins')
