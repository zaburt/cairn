class User < ApplicationRecord
  ROLES = %w[root manager member guest].freeze
  MIN_PASSWORD_LENGTH = 8
  DATE_FORMATS = { 'dmy' => '%d/%m/%Y', 'mdy' => '%m/%d/%Y', 'ymd' => '%Y-%m-%d' }.freeze
  THEMES = %w[auto light dark].freeze
  TIME_FORMATS = { '24h' => '%H:%M', '12h' => '%I:%M %p' }.freeze

  has_secure_password
  has_many :sessions, dependent: :destroy
  has_one_attached :avatar do |attachable|
    attachable.variant :thumb, resize_to_fill: [ 128, 128 ]
  end
  has_one_attached :gravatar do |attachable|
    attachable.variant :thumb, resize_to_fill: [ 128, 128 ]
  end
  has_many :event_leaders, dependent: :destroy
  has_many :event_participations, dependent: :restrict_with_exception
  has_many :events, through: :event_participations
  has_many :dues_entries, dependent: :restrict_with_exception
  has_many :push_subscriptions, dependent: :destroy
  has_many :notification_preferences, dependent: :destroy
  has_many :sent_notifications, dependent: :destroy

  normalizes :login, with: ->(v) { v.strip }
  normalizes :email, with: ->(v) { v.strip.downcase.presence }
  normalizes :phone, :license_number, :membership_number, with: ->(v) { v.strip.presence }
  normalizes :id_number, with: ->(v) { v.gsub(/\s/, '').presence }

  validates :login, presence: true, uniqueness: { case_sensitive: false },
                    format: { without: /[@\s]/ }
  validates :email, uniqueness: { case_sensitive: false }, allow_nil: true,
                    format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :name, presence: true
  validates :role, inclusion: { in: ROLES }
  validates :locale, inclusion: { in: %w[en tr] }
  validates :date_format, inclusion: { in: DATE_FORMATS.keys }
  validates :time_format, inclusion: { in: TIME_FORMATS.keys }
  validates :theme, inclusion: { in: THEMES }
  validates :password, length: { minimum: MIN_PASSWORD_LENGTH }, allow_nil: true
  validates :id_number, uniqueness: true, allow_nil: true
  validate :id_number_must_be_valid_tckn
  validate :avatar_must_be_a_small_image

  scope :active, -> { where(active: true) }
  scope :search, lambda { |q|
    if q.present?
      term = "%#{sanitize_sql_like(q.strip)}%"
      where('unaccent(name) ILIKE unaccent(:t) OR login ILIKE :t OR email ILIKE :t ' \
            'OR membership_number ILIKE :t', t: term)
    end
  }

  ROLES.each do |r|
    define_method(:"#{r}?") { role == r }
  end

  def staff? = root? || manager?

  # Whether the model insists on a value for the attribute; forms use it to mark required fields.
  def self.required_attribute?(attribute)
    validators_on(attribute).any? { |v| v.is_a?(ActiveModel::Validations::PresenceValidator) && v.options.slice(:if, :unless, :on).empty? }
  end

  def dues_summary = DuesSummary.for([ self ]).fetch(id)

  # Formats a time with this member's own date and clock settings (used outside a request, e.g. in push texts).
  def format_time(time)
    time.in_time_zone.strftime("#{DATE_FORMATS.fetch(date_format)} #{TIME_FORMATS.fetch(time_format)}")
  end

  def format_date(date)
    date.strftime(DATE_FORMATS.fetch(date_format))
  end

  def self.find_by_login(login)
    login = login.to_s.strip.downcase
    return if login.blank?
    where('lower(login) = :l OR lower(email) = :l', l: login).first
  end

  # Returns the user only for an active account with a matching password.
  # Always runs a bcrypt comparison so timing does not reveal valid logins.
  def self.authenticate_login(login, password)
    user = find_by_login(login)
    if user
      user.active? && user.authenticate(password.to_s) ? user : nil
    else
      BCrypt::Password.create('x').is_password?(password.to_s)
      nil
    end
  end

  # A unique login for people created without one: "ayse.demir" (first and last name, Turkish
  # letters folded to ASCII, middle names left out). If taken, the middle names are tried
  # ("ayse.nur.demir"), then a number is appended ("ayse.demir2").
  def self.unique_login_for(name)
    words = name.to_s.split.filter_map { |word| word.parameterize.presence }
    return numbered_login('guest') if words.empty?

    short = [ words.first, words.last ].uniq.join('.')
    [ short, words.join('.') ].uniq.each { |candidate| return candidate unless login_taken?(candidate) }
    numbered_login(short)
  end

  def self.numbered_login(base)
    return base unless login_taken?(base)

    suffix = 2
    suffix += 1 while login_taken?("#{base}#{suffix}")
    "#{base}#{suffix}"
  end

  def self.login_taken?(login) = where('lower(login) = ?', login).exists?

  def self.valid_tckn?(value)
    return false unless value.to_s.match?(/\A[1-9]\d{10}\z/)
    d = value.chars.map(&:to_i)
    odd = d[0] + d[2] + d[4] + d[6] + d[8]
    even = d[1] + d[3] + d[5] + d[7]
    d[9] == (((odd * 7) - even) % 10) && d[10] == (d[0..9].sum % 10)
  end

  GRAVATAR_TTL = 1.day
  GRAVATAR_RETRY_AFTER = 10.minutes

  # Lazily refreshes the locally stored Gravatar (no background job). Failures keep
  # the stored copy and retry after a short delay.
  def refresh_gravatar!(client: GravatarClient)
    return if avatar.attached? || email.blank?
    return if gravatar_fetched_at && gravatar_fetched_at > GRAVATAR_TTL.ago

    result = client.fetch(email)
    if result
      gravatar.attach(io: StringIO.new(result[:data]), filename: 'gravatar', content_type: result[:content_type])
    elsif gravatar.attached?
      gravatar.purge
    end
    update_columns(gravatar_fetched_at: Time.current)
  rescue GravatarClient::Error
    update_columns(gravatar_fetched_at: Time.current - GRAVATAR_TTL + GRAVATAR_RETRY_AFTER)
  end

  def avatar_image
    return avatar if avatar.attached?
    gravatar if gravatar.attached?
  end

  def initials
    name.to_s.split.first(2).map { |w| w[0].upcase }.join.presence || login.to_s[0].to_s.upcase
  end

  def deactivate!
    transaction do
      update!(active: false)
      sessions.destroy_all
    end
  end

  def reset_password!(temporary)
    transaction do
      update!(password: temporary, must_change_password: true)
      sessions.destroy_all
    end
  end

  private
    AVATAR_TYPES = %w[image/jpeg image/png image/webp].freeze
    AVATAR_MAX_SIZE = 5.megabytes

    def avatar_must_be_a_small_image
      return unless avatar.attached?
      errors.add(:avatar, :invalid) unless AVATAR_TYPES.include?(avatar.blob.content_type)
      errors.add(:avatar, :too_big) if avatar.blob.byte_size > AVATAR_MAX_SIZE
    end

    def id_number_must_be_valid_tckn
      return if id_number.blank?
      errors.add(:id_number, :invalid) unless self.class.valid_tckn?(id_number)
    end
end
