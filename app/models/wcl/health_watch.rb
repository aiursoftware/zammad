# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# WCL customization: runs the health check (Admin > System > Monitoring) every 10 minutes, so
# problems reach the admins instead of waiting for someone to open that page:
#
# - an email to every admin (full "admin" permission, e.g. the Admin role) when a problem has been there for two
#   checks in a row (a one-off hiccup does not page anyone), again every 24 hours while it lasts,
#   and once more when everything is fine again;
# - a warning in the desktop app for the same admins (see wcl_health_alert.coffee), fed by #state.
#
# Problems are matched by their text with the numbers taken out, so "missing 1 of 12" turning into
# "missing 2 of 13" is the same problem, not a new email.
module Wcl::HealthWatch
  STATE_SETTING  = 'wcl_health_state'.freeze
  REMIND_AFTER   = 24.hours
  CONFIRM_CHECKS = 2

  # { 'issues' => [...], 'checked_at' => iso8601, 'since' => iso8601 | nil }, as shown in the app.
  def self.state
    stored = Setting.get(STATE_SETTING)
    stored.is_a?(Hash) ? stored : {}
  end

  def self.run!
    previous = state
    seen     = sightings(previous, current_issues)
    alerts   = seen.select { |_issue, count| count >= CONFIRM_CHECKS }.keys
    kind     = alert_kind(previous, alerts)

    notify_admins(kind, alerts, new_keys(previous, alerts)) if kind
    store(previous, alerts, seen, kind)
    alerts
  end

  # How many checks in a row have reported each current problem: { issue => count }.
  def self.sightings(previous, issues)
    counts = previous['seen'] || {}
    issues.index_with { |issue| counts[key(issue)].to_i + 1 }
  end

  # :problem for a new problem or a 24-hour reminder, :resolved when all is fine again, else nil.
  def self.alert_kind(previous, alerts)
    return :resolved if alerts.empty? && previous['alerted_keys'].present?
    return if alerts.empty?
    return :problem if new_keys(previous, alerts).any?

    last_alert = previous['last_alert_at'].presence && Time.zone.parse(previous['last_alert_at'])
    :problem if last_alert && last_alert < REMIND_AFTER.ago
  end

  def self.new_keys(previous, alerts)
    alerts.map { |issue| key(issue) } - (previous['alerted_keys'] || [])
  end

  def self.store(previous, alerts, seen, kind)
    now = Time.zone.now.iso8601

    Setting.set(STATE_SETTING, {
                  'issues'        => alerts,
                  'checked_at'    => now,
                  'since'         => alerts.any? ? (previous['since'].presence || now) : nil,
                  'seen'          => seen.transform_keys { |issue| key(issue) },
                  'alerted_keys'  => kind == :resolved ? [] : alerted_keys(previous, alerts, kind),
                  'last_alert_at' => kind == :problem ? now : previous['last_alert_at'],
                })
  end

  def self.alerted_keys(previous, alerts, kind)
    return alerts.map { |issue| key(issue) } if kind == :problem

    previous['alerted_keys'] || []
  end

  def self.current_issues
    checker = MonitoringHelper::HealthChecker.new
    checker.check_health
    checker.response.issues.map(&:to_s).uniq
  rescue => e
    ["Health check could not run: #{e.message}"]
  end

  def self.key(issue)
    issue.gsub(%r{\d+}, '#')
  end

  def self.recipients
    User.with_permissions('admin').where(active: true).where.not(email: [nil, ''])
  end

  def self.notify_admins(kind, issues, new_keys)
    subject = if kind == :resolved
                "[#{Setting.get('product_name')}] All system problems are solved"
              else
                "[#{Setting.get('product_name')}] #{issues.size} system problem#{'s' if issues.size != 1} need attention"
              end
    body = email_body(kind, issues, new_keys)

    recipients.find_each do |user|
      NotificationFactory::Mailer.deliver(recipient: user, subject: subject, body: body, content_type: 'text/html')
    rescue => e
      Rails.logger.error "WCL health alert to #{user.email} failed: #{e.message}"
    end
  end

  def self.email_body(kind, issues, new_keys)
    link = "#{Setting.get('http_type')}://#{Setting.get('fqdn')}/#system/monitoring"
    esc  = ->(text) { ERB::Util.html_escape(text) }

    if kind == :resolved
      return "<p>The health check finds no problems any more.</p><p><a href=\"#{esc.call(link)}\">Admin &gt; System &gt; Monitoring</a></p>"
    end

    items = issues.map do |issue|
      tag = new_keys.include?(key(issue)) ? '<strong>New:</strong> ' : ''
      "<li>#{tag}#{esc.call(issue)}</li>"
    end

    <<~HTML
      <p>The health check of #{esc.call(Setting.get('product_name'))} found #{issues.size == 1 ? 'a problem' : 'problems'}:</p>
      <ul>#{items.join}</ul>
      <p>Details and fixes: <a href="#{esc.call(link)}">Admin &gt; System &gt; Monitoring</a>.
      You get this email again in 24 hours if it is not solved, and once more when it is.</p>
    HTML
  end
  private_class_method :current_issues, :sightings, :alert_kind, :new_keys, :store, :alerted_keys,
                       :key, :recipients, :notify_admins, :email_body
end
