class ReportsController < ApplicationController
  before_action { authorize! :read, :reports }
  before_action :build_report
  before_action :load_filter_options

  def index
    first = 5.months.ago.beginning_of_month
    counts = Event.where(status: 'published', starts_at: first..Time.current.end_of_month)
                  .pluck(:starts_at).map { |t| t.in_time_zone.beginning_of_month.to_date }.tally
    @monthly = (0..5).map { |i| (first + i.months).to_date.then { |d| [ d, counts.fetch(d, 0) ] } }
  end

  def members
    @sort = Report::MEMBER_SORTS.key?(params[:sort]) ? params[:sort] : 'attended'
    @dir = params[:dir].presence_in(%w[asc desc]) || (@sort == 'name' ? 'asc' : 'desc')
    @rows = @report.member_stats(sort: @sort, dir: @dir)
    respond_to do |format|
      format.html
      format.csv do
        rows = @rows.map do |u|
          [ u.name, u.login, u.attended_count, u.no_show_count, u.cancelled_count, u.registered_count,
            u.attendance_rate && (u.attendance_rate * 100).round, u.last_event_name, fmt_time(u.last_attended_at) ]
        end
        send_csv 'members', t('reports.members.csv_headers').split('|'), rows
      end
    end
  end

  def events
    @sort = Report::EVENT_SORTS.key?(params[:sort]) ? params[:sort] : 'date'
    @dir = params[:dir].presence_in(%w[asc desc]) || 'desc'
    @rows = @report.event_stats(sort: @sort, dir: @dir)
    respond_to do |format|
      format.html
      format.csv do
        rows = @rows.map do |e|
          [ e.name, fmt_time(e.starts_at), e.event_type.name, t("events.statuses.#{e.display_status}"), e.registered_count,
            e.attended_count, e.no_show_count, e.cancelled_count, e.attendance_rate && (e.attendance_rate * 100).round ]
        end
        send_csv 'events', t('reports.events.csv_headers').split('|'), rows
      end
    end
  end

  private
    def build_report
      @report = Report.new(params.permit(:q, :from, :to, event_type_ids: [], user_ids: [], statuses: [], label_ids: []))
    end

    def load_filter_options
      @event_types = EventType.order(:name)
      @labels = Label.order(:name)
      @members = User.order(:name)
    end

    def send_csv(name, headers, rows)
      send_data Report.csv(headers, rows), type: 'text/csv; charset=utf-8',
                                           filename: "cairn-#{name}-#{Date.current.iso8601}.csv"
    end

    def fmt_time(time) = helpers.fmt_time(time)
end
