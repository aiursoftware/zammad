# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# WCL customization: Admin > System > Search index. Compares the people, organizations and tickets in
# the database with the Elasticsearch index and puts missing ones back. Records go missing when the
# background worker was down while they were saved, after a restore without
# `rails zammad:searchindex:rebuild`, or when they were written to the database directly; search
# (e.g. the customer field) then cannot find them.
#
# Runs every hour (scheduler, see Wcl::Setup.search_index_repair_schedule), on demand from the admin
# page (WclSearchIndexRepairJob) and as a health check (MonitoringHelper::HealthChecker::SearchIndex).
module Wcl::SearchIndexHealth
  MODELS     = %w[User Organization Ticket].freeze
  BATCH_SIZE = 1_000
  CACHE_KEY  = 'wcl_search_index_last_repair'.freeze
  RUNNING_KEY = 'wcl_search_index_repair_running'.freeze

  class Error < StandardError; end

  # { enabled:, models: [{ name:, in_database:, in_index:, missing: }], last_repair:, running: }
  # `missing` is exact (ids compared in batches); pass `exact: false` for the cheap count-only check.
  def self.status(exact: true)
    return { enabled: false, models: [], last_repair: last_repair, running: running? } if !SearchIndexBackend.enabled?

    models = MODELS.map do |name|
      in_database = indexable(name).count
      in_index    = index_count(name)

      {
        name:        name,
        in_database: in_database,
        in_index:    in_index,
        missing:     exact ? missing_ids(name).size : [in_database - in_index.to_i, 0].max,
      }
    end

    { enabled: true, models: models, last_repair: last_repair, running: running? }
  end

  # Adds every record that is in the database but not in the index; returns { 'User' => 3, ... }.
  def self.repair!
    return {} if !SearchIndexBackend.enabled?

    Rails.cache.write(RUNNING_KEY, true, expires_in: 1.hour)

    repaired = MODELS.index_with do |name|
      ids = missing_ids(name)
      indexable(name).where(id: ids).find_each(&:search_index_update_backend)
      ids.size
    end
    SearchIndexBackend.refresh

    Rails.cache.write(CACHE_KEY, { at: Time.zone.now.iso8601, repaired: repaired }, expires_in: 30.days)
    Rails.logger.info "WCL search index: re-indexed #{repaired.inspect}" if repaired.values.any?(&:positive?)
    repaired
  ensure
    Rails.cache.delete(RUNNING_KEY)
  end

  def self.missing_ids(name)
    indexable(name).in_batches(of: BATCH_SIZE).flat_map do |batch|
      ids = batch.pluck(:id)
      ids - indexed_ids(name, ids)
    end
  end

  def self.last_repair
    Rails.cache.read(CACHE_KEY)
  end

  def self.running?
    Rails.cache.read(RUNNING_KEY).present?
  end

  # nil when the index cannot be read (e.g. Elasticsearch is down).
  def self.index_count(name)
    response = SearchIndexBackend.make_request(index_url(name, '_count'))
    return if !response.success?

    response.data['count'].to_i
  end

  def self.indexed_ids(name, ids)
    response = SearchIndexBackend.make_request(
      index_url(name, '_search'),
      data:   { query: { ids: { values: ids.map(&:to_s) } }, _source: false, size: ids.size },
      method: :post,
    )
    raise Error, "Elasticsearch did not answer for #{name} (HTTP #{response.code})." if !response.success?

    response.data.dig('hits', 'hits').to_a.map { |hit| hit['_id'].to_i }
  end

  # The system user (id 1) is never indexed, see User#ignore_search_indexing?.
  def self.indexable(name)
    return User.where.not(id: 1) if name == 'User'

    name.constantize.all
  end

  def self.index_url(name, action)
    SearchIndexBackend.build_url(type: name, action: action, with_pipeline: false, with_document_type: false)
  end
  private_class_method :index_url, :indexable
end
