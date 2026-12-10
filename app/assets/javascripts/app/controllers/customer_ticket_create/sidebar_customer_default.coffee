class App.SidebarCustomerDefault extends App.Controller
  constructor: (params) ->
    super
    return if @permissionCheck('ticket.agent')
    return if !@permissionCheck('ticket.customer')
    @render()

  sidebarItem: =>
    return if @permissionCheck('ticket.agent')
    return if !@permissionCheck('ticket.customer')

    @item = {
      name: 'sidebar_customer_default'
      badgeIcon: 'info'
      sidebarHead: __('What can you do here?')
      sidebarCallback: @renderSidebar
    }
    @item

  renderSidebar: (el) =>
    if el
      @el = el

    @render()

  render: ->
    # WCL customization: what the form is for and what makes a good request.
    svg = App.WclEmployeeHome.svg
    tips = [
      ['check', __('Write a short, clear summary.')]
      ['file',  __('Describe the problem in detail: what happened and what you already tried.')]
      ['clip',  __('Attach screenshots or photos if they help.')]
      ['clock', __('Set a target date if it is needed by a certain day.')]
    ]
    html = "<p class=\"wcl-guide-intro\">#{App.i18n.translateInline('Create a request for IT, facilities, maintenance or other internal services. The team replies here and by email.')}</p>"
    html += '<ul class="wcl-guide-tips">'
    for [icon, text] in tips
      html += "<li>#{svg(icon)}<span>#{App.i18n.translateInline(text)}</span></li>"
    html += '</ul>'
    @html "<div class=\"wcl-guide\">#{html}</div>"

App.Config.set('1000-SidebarCustomerDefault', App.SidebarCustomerDefault, 'TicketCreateSidebar')
