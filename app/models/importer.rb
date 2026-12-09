require 'csv'
require 'roo'

# Bulk import of users, events or a hike report from a CSV or Excel file. The whole file is applied in one
# transaction: any row error, or a dry run, rolls everything back so nothing is half imported.
#
# A hike report is the club's own attendance sheet: event details above a table of hikers
# (headed "Yürüyüşe Katılanlar"). It creates or matches the event, the people, their boarding stops,
# their attendance and, for members, their fee as a dues debt.
class Importer
  KINDS = %w[users events report].freeze
  MAX_BYTES = 2.megabytes
  MAX_ROWS = 2000
  TIME_FORMATS = [ '%d/%m/%Y %H:%M', '%d.%m.%Y %H:%M', '%Y-%m-%d %H:%M', '%d/%m/%Y', '%d.%m.%Y', '%Y-%m-%d' ].freeze
  TRUE_VALUES = %w[1 true yes y evet x].freeze
  USER_COLUMNS = %w[name login email phone id_number license_number membership_number membership_started_on role password].freeze
  EVENT_COLUMNS = %w[name starts_at ends_at type status registration_deadline self_registration distance labels stops leaders].freeze
  REPORT_TABLE = 'yuruyuse katilanlar'.freeze
  REPORT_COLUMNS = {
    'ad soyad' => 'name', 'adi soyadi' => 'name', 'isim' => 'name', 'name' => 'name',
    'durak' => 'stop', 'cep no' => 'phone', 'telefon' => 'phone', 'lisans no' => 'license_number',
    't.c. no' => 'id_number', 'tc no' => 'id_number', 'tc' => 'id_number',
    'uc. (tl)' => 'fee', 'ucret' => 'fee', 'ucret (tl)' => 'fee'
  }.freeze
  REPORT_FACTS = { 'yuruyus tarihi' => 'date', 'yuruyus rotasi' => 'name', 'yol mesafesi' => 'distance', 'yuruyus lideri' => 'leader' }.freeze
  REPORT_EVENT_TYPE = 'Day trip'.freeze
  REPORT_START_HOUR = 8

  Result = Struct.new(:kind, :dry_run, :created, :errors, :passwords, :summary, keyword_init: true) do
    def ok? = errors.empty?
  end

  class InvalidFile < StandardError; end

  def self.template(kind)
    row = if kind == 'users'
            [ 'Ayşe Demir', 'ayse', 'ayse@example.org', '0555 000 00 00', '', '', '', '2024-01-15', 'member', '' ]
          else
            [ 'Aladağlar Camp', '19/12/2026 09:00', '22/12/2026 18:00', 'Camp', 'draft', '', 'no', '12', 'Climbing|Winter', 'Kızılay|Batıkent', 'onur' ]
          end
    columns = kind == 'users' ? USER_COLUMNS : EVENT_COLUMNS
    "\uFEFF#{CSV.generate(col_sep: ';') { |csv| csv << columns << row }}"
  end

  def initialize(kind, data, creator:, dry_run: true, event_id: nil)
    raise InvalidFile, 'kind' unless KINDS.include?(kind)

    @kind = kind
    @creator = creator
    @dry_run = dry_run
    @chosen_event = Event.find_by(id: event_id) if event_id.present?
    raise InvalidFile, 'report_event' if event_id.present? && @chosen_event.nil?

    @errors = []
    @passwords = []
    @summary = Hash.new(0)
    @created = 0
    @rows = parse(data)
    @event = resolve_report_event if @kind == 'report'
  end

  def call
    ActiveRecord::Base.transaction do
      @event = save_report_event if @kind == 'report'
      @rows.each_with_index { |row, i| import_row(row, row['_line'] || (i + 2)) }
      raise ActiveRecord::Rollback if @dry_run || @errors.any?
    end
    Result.new(kind: @kind, dry_run: @dry_run, created: @created, errors: @errors, summary: @summary,
               passwords: @errors.any? || @dry_run ? [] : @passwords)
  end

  private
    def parse(data)
      raise InvalidFile, 'too_big' if data.bytesize > MAX_BYTES

      grid = grid(data, keep_blank: @kind == 'report')
      rows = @kind == 'report' ? report_rows(grid) : rows_from_grid(grid)
      raise InvalidFile, 'too_many_rows' if rows.size > MAX_ROWS

      rows
    end

    # Every cell as a stripped string; Excel and CSV files end up in the same shape.
    def grid(data, keep_blank: false)
      lines = data.byteslice(0, 2) == 'PK' ? grid_from_xlsx(data) : grid_from_csv(data)
      keep_blank ? lines : lines.reject { |r| r.all?(&:blank?) }
    end

    def grid_from_csv(data)
      text = data.dup.force_encoding('UTF-8').delete_prefix("\uFEFF")
      raise InvalidFile, 'encoding' unless text.valid_encoding?

      first = text.lines.first.to_s
      separator = first.count(';') >= first.count(',') ? ';' : ','
      CSV.parse(text, col_sep: separator).map { |r| r.map { |v| v.to_s.strip } }
    rescue CSV::MalformedCSVError
      raise InvalidFile, 'malformed'
    end

    def grid_from_xlsx(data)
      Tempfile.create([ 'import', '.xlsx' ], binmode: true) do |file|
        file.write(data)
        file.flush
        Roo::Excelx.new(file.path).sheet(0).to_a.map { |line| line.map { |v| cell_text(v) } }
      end
    rescue Zip::Error, ArgumentError, IOError, RuntimeError
      raise InvalidFile, 'malformed'
    end

    def rows_from_grid(grid)
      headers = (grid.first || []).map { |h| h.to_s.strip.downcase }
      grid.drop(1).map { |line| headers.zip(line.map(&:to_s)).to_h.except('') }
    end

    def cell_text(value)
      case value
      when DateTime, Time then value.strftime('%Y-%m-%d %H:%M')
      when Date then value.strftime('%Y-%m-%d')
      when Float then value == value.to_i ? value.to_i.to_s : value.to_s
      else value.to_s.strip
      end
    end

    def import_row(row, line)
      return import_attendee(row, line) if @kind == 'report'

      record = @kind == 'users' ? build_user(row) : build_event(row)
      if record.save
        @created += 1
      else
        @errors << [ line, record.errors.full_messages.to_sentence ]
      end
    rescue ArgumentError, ActiveRecord::RecordNotFound, ActiveRecord::RecordInvalid => e
      @errors << [ line, e.message ]
    end

    def build_user(row)
      password = row['password'].presence
      generated = password.nil?
      password ||= SecureRandom.alphanumeric(10)
      login = row['login'].presence || User.unique_login_for(row['name'])
      user = User.new(row.slice('name', 'email', 'phone', 'id_number', 'license_number', 'membership_number')
                         .merge(login: login, password: password, role: row['role'].presence || 'member',
                                membership_started_on: parse_time(row['membership_started_on'])&.to_date,
                                must_change_password: generated))
      @passwords << [ user.login, password ] if generated
      user
    end

    def build_event(row)
      type = row['type'].presence && EventType.find_or_create_by!(name: row['type'])
      event = Event.new(name: row['name'], starts_at: parse_time(row['starts_at']), ends_at: parse_time(row['ends_at']),
                        registration_deadline: parse_time(row['registration_deadline']), event_type: type,
                        distance: row['distance'].presence&.tr(',', '.'),
                        status: row['status'].presence || 'draft', self_registration: TRUE_VALUES.include?(row['self_registration'].to_s.downcase),
                        created_by: @creator)
      event.labels = names(row['labels']).map { |n| Label.where('lower(name) = ?', n.downcase).first || Label.create!(name: n, user: @creator) }
      event.stops = names(row['stops']).map { |n| Stop.where('lower(name) = ?', n.downcase).first || Stop.create!(name: n) }
      event.leaders = names(row['leaders']).map { |l| User.find_by_login(l) or raise ArgumentError, "unknown leader: #{l}" }
      event
    end

    def fold(value) = I18n.transliterate(value.to_s).downcase.squish

    # Event details above the table become @facts; the numbered rows under the header are the hikers.
    def report_rows(grid)
      header_at = grid.index { |r| r.any? { |c| fold(c) == REPORT_TABLE } } or raise InvalidFile, 'report_table'
      header = grid[header_at]
      title_col = header.index { |c| fold(c) == REPORT_TABLE }
      columns = {}
      header.each_with_index { |h, i| (key = REPORT_COLUMNS[fold(h)]) && columns[key] ||= i }
      columns['name'] ||= header[title_col + 1].blank? ? title_col + 1 : title_col

      @facts = report_facts(grid.first(header_at))
      grid.each_with_index.drop(header_at + 1).take_while { |line, _| line[title_col].to_s.match?(/\A\d+\z/) }.filter_map do |line, i|
        row = columns.transform_values { |c| line[c].to_s.strip }.merge('_line' => i + 1)
        row if row['name'].present?
      end
    end

    def report_facts(lines)
      lines.each_with_object({}) do |line, facts|
        at = line.index(&:present?) or next
        key = REPORT_FACTS.find { |label, _| fold(line[at]).start_with?(label) }&.last or next
        facts[key] = line.drop(at + 1).find(&:present?).to_s
      end
    end

    def resolve_report_event
      return @chosen_event if @chosen_event

      raise InvalidFile, 'report_event' if @facts['name'].blank? || @facts['date'].blank?

      day = parse_time(@facts['date'])
      Event.where(starts_at: day.all_day).detect { |e| fold(e.name) == fold(@facts['name']) } ||
        Event.new(name: @facts['name'], starts_at: day + REPORT_START_HOUR.hours, status: 'published', created_by: @creator,
                  distance: @facts['distance'].presence&.tr(',', '.'),
                  event_type: EventType.find_or_create_by!(name: REPORT_EVENT_TYPE))
    rescue ArgumentError
      raise InvalidFile, 'report_event'
    end

    def save_report_event
      event = @event
      @summary[event.new_record? ? :events_created : :events_matched] += 1
      event.save!
      leader = @facts['leader'].present? && find_person(name: @facts['leader'])
      event.leaders << leader if leader && event.leaders.exclude?(leader)
      event
    rescue ActiveRecord::RecordInvalid => e
      @errors << [ 0, e.message ]
      nil
    end

    def import_attendee(row, line)
      return unless @event

      user = person_for(row, line) or return
      stop = row['stop'].present? && event_stop_for(row['stop'])
      participation = EventParticipation.find_or_initialize_by(event: @event, user: user)
      if participation.new_record?
        participation.status = @event.past? ? 'attended' : 'registered'
        participation.registered_at = [ @event.starts_at, Time.current ].min
        @summary[:participations] += 1
        @created += 1
      end
      participation.stop ||= stop if stop
      participation.save!
      record_fee(user, row['fee'])
    end

    def person_for(row, line)
      user, how = find_person(name: row['name'], id_number: row['id_number'], phone: row['phone'], with_how: true)
      if how == :name && user.id_number.present? && row['id_number'].present? && user.id_number != row['id_number'].gsub(/\s/, '')
        @errors << [ line, I18n.t('imports.report.id_conflict', name: row['name']) ]
        return
      end
      user ? update_person(user, row, line) : create_person(row, line)
    end

    def find_person(name:, id_number: nil, phone: nil, with_how: false)
      found = if id_number.present? && (u = User.find_by(id_number: id_number.gsub(/\s/, ''))) then [ u, :id_number ]
              elsif (digits = phone.to_s.gsub(/\D/, '')).size >= 10 &&
                    (u = User.where("regexp_replace(phone, '\\D', '', 'g') LIKE ?", "%#{digits.last(10)}").first)
                [ u, :phone ]
              elsif (u = User.where('unaccent(name) ILIKE unaccent(?)', User.sanitize_sql_like(name)).detect { |c| fold(c.name) == fold(name) })
                [ u, :name ]
              end
      with_how ? found : found&.first
    end

    def create_person(row, line)
      password = SecureRandom.alphanumeric(10)
      user = User.new(name: row['name'], login: User.unique_login_for(row['name']), phone: row['phone'], id_number: row['id_number'],
                      license_number: row['license_number'], role: row['license_number'].present? ? 'member' : 'guest',
                      locale: 'tr', password: password, must_change_password: true)
      return unless save_person(user, line)

      @passwords << [ user.login, password ]
      @summary[:users_created] += 1
      user
    end

    def update_person(user, row, line)
      @summary[:users_matched] += 1
      %w[phone id_number license_number].each { |attr| user[attr] = row[attr] if user[attr].blank? && row[attr].present? }
      user.role = 'member' if user.role == 'guest' && user.license_number.present?
      save_person(user, line)
    end

    # Returns the user, or nil after recording why it could not be saved.
    def save_person(user, line)
      return user if user.save

      @errors << [ line, "#{user.name}: #{user.errors.full_messages.to_sentence}" ]
      nil
    end

    def event_stop_for(name)
      stop = Stop.where('unaccent(name) ILIKE unaccent(?)', Stop.sanitize_sql_like(name)).detect { |s| fold(s.name) == fold(name) }
      @summary[:stops_created] += 1 unless stop
      stop ||= Stop.create!(name: name)
      @event.event_stops.find_or_create_by!(stop: stop)
    end

    # Members owe the fee of the hike; guests pay on the spot and have no dues account.
    def record_fee(user, fee)
      amount = BigDecimal(fee.to_s.gsub(/[^\d,.]/, '').then { |f| f.include?(',') ? f.delete('.').tr(',', '.') : f }.presence || '0')
      return unless amount.positive? && user.role != 'guest'
      return if DuesEntry.exists?(user: user, kind: 'debt', note: @event.name, entered_on: @event.starts_at.to_date)

      DuesEntry.create!(user: user, kind: 'debt', amount: amount, note: @event.name, entered_on: @event.starts_at.to_date, created_by: @creator)
      @summary[:fees] += 1
    end

    def names(value) = value.to_s.split('|').map(&:strip).compact_blank.uniq

    def parse_time(value)
      return if value.blank?

      TIME_FORMATS.each do |format|
        return Time.zone.strptime(value, format)
      rescue ArgumentError
        next
      end
      raise ArgumentError, "invalid date: #{value}"
    end
end
