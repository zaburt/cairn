require 'csv'
require 'roo'

# Bulk import of users or events from a CSV file. The whole file is applied in one transaction:
# any row error, or a dry run, rolls everything back so nothing is half imported.
class Importer
  KINDS = %w[users events].freeze
  MAX_BYTES = 2.megabytes
  MAX_ROWS = 2000
  TIME_FORMATS = [ '%d/%m/%Y %H:%M', '%d.%m.%Y %H:%M', '%Y-%m-%d %H:%M', '%d/%m/%Y', '%d.%m.%Y', '%Y-%m-%d' ].freeze
  TRUE_VALUES = %w[1 true yes y evet x].freeze
  USER_COLUMNS = %w[name login email phone id_number license_number membership_number membership_started_on role password].freeze
  EVENT_COLUMNS = %w[name starts_at ends_at type status registration_deadline self_registration labels stops leaders].freeze

  Result = Struct.new(:kind, :dry_run, :created, :errors, :passwords, keyword_init: true) do
    def ok? = errors.empty?
  end

  class InvalidFile < StandardError; end

  def self.template(kind)
    row = if kind == 'users'
            [ 'Ayşe Demir', 'ayse', 'ayse@example.org', '0555 000 00 00', '', '', '', '2024-01-15', 'member', '' ]
          else
            [ 'Aladağlar Camp', '19/12/2026 09:00', '22/12/2026 18:00', 'Camp', 'draft', '', 'no', 'Climbing|Winter', 'Kızılay|Batıkent', 'onur' ]
          end
    columns = kind == 'users' ? USER_COLUMNS : EVENT_COLUMNS
    "\uFEFF#{CSV.generate(col_sep: ';') { |csv| csv << columns << row }}"
  end

  def initialize(kind, data, creator:, dry_run: true)
    raise InvalidFile, 'kind' unless KINDS.include?(kind)

    @kind = kind
    @creator = creator
    @dry_run = dry_run
    @rows = parse(data)
    @errors = []
    @passwords = []
    @created = 0
  end

  def call
    ActiveRecord::Base.transaction do
      @rows.each_with_index { |row, i| import_row(row, i + 2) }
      raise ActiveRecord::Rollback if @dry_run || @errors.any?
    end
    Result.new(kind: @kind, dry_run: @dry_run, created: @created, errors: @errors, passwords: @errors.any? || @dry_run ? [] : @passwords)
  end

  private
    def parse(data)
      raise InvalidFile, 'too_big' if data.bytesize > MAX_BYTES

      rows = data.byteslice(0, 2) == 'PK' ? rows_from_xlsx(data) : rows_from_csv(data)
      raise InvalidFile, 'too_many_rows' if rows.size > MAX_ROWS

      rows
    end

    def rows_from_csv(data)
      text = data.dup.force_encoding('UTF-8').delete_prefix("\uFEFF")
      raise InvalidFile, 'encoding' unless text.valid_encoding?

      first = text.lines.first.to_s
      separator = first.count(';') >= first.count(',') ? ';' : ','
      CSV.parse(text, headers: true, col_sep: separator, skip_blanks: true,
                      header_converters: ->(h) { h.to_s.strip.downcase }).map { |r| r.to_h.transform_values { |v| v.to_s.strip } }
    rescue CSV::MalformedCSVError
      raise InvalidFile, 'malformed'
    end

    def rows_from_xlsx(data)
      Tempfile.create([ 'import', '.xlsx' ], binmode: true) do |file|
        file.write(data)
        file.flush
        lines = Roo::Excelx.new(file.path).sheet(0).to_a.reject { |r| r.all?(&:blank?) }
        headers = (lines.shift || []).map { |h| h.to_s.strip.downcase }
        lines.map { |line| headers.zip(line.map { |v| cell_text(v) }).to_h.except('') }
      end
    rescue Zip::Error, ArgumentError, IOError, RuntimeError
      raise InvalidFile, 'malformed'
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
                        status: row['status'].presence || 'draft', self_registration: TRUE_VALUES.include?(row['self_registration'].to_s.downcase),
                        created_by: @creator)
      event.labels = names(row['labels']).map { |n| Label.where('lower(name) = ?', n.downcase).first || Label.create!(name: n, user: @creator) }
      event.stops = names(row['stops']).map { |n| Stop.where('lower(name) = ?', n.downcase).first || Stop.create!(name: n) }
      event.leaders = names(row['leaders']).map { |l| User.find_by_login(l) or raise ArgumentError, "unknown leader: #{l}" }
      event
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
