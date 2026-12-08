require 'csv'

# Report queries over participations. Only `attended` counts as joining an event.
class Report
  attr_reader :q, :from, :to, :event_type_ids, :label_ids, :leader_ids, :user_ids, :statuses

  def initialize(params = {})
    params = params.to_h.with_indifferent_access
    @q = params[:q].to_s.strip.presence
    @from = parse_date(params[:from])
    @to = parse_date(params[:to])
    @event_type_ids = Array(params[:event_type_ids]).compact_blank.map(&:to_i)
    @label_ids = Array(params[:label_ids]).compact_blank.map(&:to_i)
    @leader_ids = Array(params[:leader_ids]).compact_blank.map(&:to_i)
    @user_ids = Array(params[:user_ids]).compact_blank.map(&:to_i)
    @statuses = Array(params[:statuses]) & EventParticipation::STATUSES
  end

  # Participation rows (any status unless filtered) with event and user loaded.
  def participations
    filtered.joins(:user).includes(:user, event: :event_type)
  end

  def filtered(with_statuses: true)
    scope = EventParticipation.joins(:event).where(events: { status: %w[published cancelled] })
    scope = scope.where('events.starts_at >= ?', from.beginning_of_day) if from
    scope = scope.where('events.starts_at <= ?', to.end_of_day) if to
    scope = scope.where(events: { event_type_id: event_type_ids }) if event_type_ids.any?
    scope = scope.where(events: { id: Event.with_labels(label_ids).select(:id) }) if label_ids.any?
    scope = scope.where(events: { id: Event.with_leaders(leader_ids).select(:id) }) if leader_ids.any?
    scope = scope.where(user_id: user_ids) if user_ids.any?
    scope = scope.where(status: statuses) if with_statuses && statuses.any?
    scope
  end

  EVENT_SORTS = {
    'name' => 'events.name', 'date' => 'events.starts_at', 'type' => 'event_types.name', 'status' => 'events.status',
    'registered' => 'registered_count', 'attended' => 'attended_count', 'no_show' => 'no_show_count',
    'cancelled' => 'cancelled_count', 'rate' => 'attendance_rate'
  }.freeze

  # One row per event (including events nobody joined) with participation counts and attendance rate.
  # Counting and sorting happen in the database; the member filter limits whose participations are counted.
  def event_stats(sort: 'date', dir: 'desc')
    sort = 'date' unless EVENT_SORTS.key?(sort)
    dir = dir == 'asc' ? 'ASC' : 'DESC'
    events.joins(:event_type).joins("LEFT JOIN (#{event_stats_sql}) stats ON stats.event_id = events.id")
          .select('events.*', *event_stat_columns)
          .reorder(Arel.sql("#{EVENT_SORTS.fetch(sort)} #{dir} NULLS LAST"), 'events.starts_at DESC', 'events.id')
  end

  def events
    scope = Event.where(status: %w[published cancelled]).search(q)
    scope = scope.where('events.starts_at >= ?', from.beginning_of_day) if from
    scope = scope.where('events.starts_at <= ?', to.end_of_day) if to
    scope = scope.where(event_type_id: event_type_ids) if event_type_ids.any?
    scope = scope.where(id: Event.with_labels(label_ids).select(:id)) if label_ids.any?
    scope = scope.where(id: Event.with_leaders(leader_ids).select(:id)) if leader_ids.any?
    scope
  end

  MEMBER_SORTS = {
    'name' => 'users.name', 'attended' => 'attended_count', 'no_show' => 'no_show_count',
    'cancelled' => 'cancelled_count', 'registered' => 'registered_count',
    'rate' => 'attendance_rate', 'last' => 'last_attended_at'
  }.freeze

  # One row per active member with participation counts, attendance rate and last attended event.
  # Counting and sorting happen in the database; statuses are not filtered because they are the columns.
  def member_stats(sort: 'attended', dir: nil)
    sort = 'attended' unless MEMBER_SORTS.key?(sort)
    dir ||= sort == 'name' ? 'asc' : 'desc'
    dir = dir == 'desc' ? 'DESC' : 'ASC'
    users.joins("LEFT JOIN (#{stats_sql}) stats ON stats.user_id = users.id")
         .select('users.*', *stat_columns)
         .reorder(Arel.sql("#{MEMBER_SORTS.fetch(sort)} #{dir} NULLS LAST"), 'users.name', 'users.id')
  end

  def users
    scope = User.active.search(q).order(:name)
    scope = scope.where(id: user_ids) if user_ids.any?
    scope
  end

  def self.csv(headers, rows)
    "\uFEFF" + CSV.generate(col_sep: ';') do |csv|
      csv << headers
      rows.each { |row| csv << row.map { |cell| safe_cell(cell) } }
    end
  end

  # Prevents spreadsheet formula injection from user-entered text.
  def self.safe_cell(value)
    text = value.to_s
    text.match?(/\A[=+\-@\t\r]/) ? "'#{text}" : text
  end

  private
    def event_stats_sql
      count = ->(status) { "COUNT(*) FILTER (WHERE status = '#{status}')" }
      scope = EventParticipation.reorder(nil).group(:event_id)
      scope = scope.where(user_id: user_ids) if user_ids.any?
      scope.select('event_id', *%w[registered attended no_show cancelled].map { |st| "#{count.call(st)} AS #{st}" }).to_sql
    end

    def event_stat_columns
      [ *%w[registered attended no_show cancelled].map { |st| "COALESCE(stats.#{st}, 0) AS #{st}_count" },
        'CASE WHEN COALESCE(stats.attended, 0) + COALESCE(stats.no_show, 0) = 0 THEN NULL ' \
        'ELSE COALESCE(stats.attended, 0)::float / (stats.attended + stats.no_show) END AS attendance_rate' ]
    end

    def stats_sql
      count = ->(status) { "COUNT(*) FILTER (WHERE event_participations.status = '#{status}')" }
      filtered(with_statuses: false).reorder(nil).group('event_participations.user_id').select(
        'event_participations.user_id',
        "#{count.call('attended')} AS attended", "#{count.call('no_show')} AS no_show",
        "#{count.call('cancelled')} AS cancelled", "#{count.call('registered')} AS registered",
        "MAX(events.starts_at) FILTER (WHERE event_participations.status = 'attended') AS last_at"
      ).to_sql
    end

    def stat_columns
      [ 'COALESCE(stats.attended, 0) AS attended_count', 'COALESCE(stats.no_show, 0) AS no_show_count',
        'COALESCE(stats.cancelled, 0) AS cancelled_count', 'COALESCE(stats.registered, 0) AS registered_count',
        'CASE WHEN COALESCE(stats.attended, 0) + COALESCE(stats.no_show, 0) = 0 THEN NULL ' \
        'ELSE COALESCE(stats.attended, 0)::float / (stats.attended + stats.no_show) END AS attendance_rate',
        'stats.last_at AS last_attended_at',
        "#{latest_attended_sql('events.name')} AS last_event_name", "#{latest_attended_sql('events.id')} AS last_event_id" ]
    end

    def attended_scope_sql
      filtered(with_statuses: false).attended.where('event_participations.user_id = users.id')
    end

    def latest_attended_sql(column)
      attended_scope_sql.reorder('events.starts_at DESC').limit(1).select(column).to_sql.then { |q| "(#{q})" }
    end

    def parse_date(value)
      Date.iso8601(value.to_s) if value.present?
    rescue ArgumentError
      nil
    end
end
