class Event < ApplicationRecord
  STATUSES = %w[draft published cancelled].freeze

  belongs_to :event_type
  belongs_to :created_by, class_name: 'User', optional: true
  has_and_belongs_to_many :labels
  has_many :event_participations, dependent: :destroy
  has_many :participants, through: :event_participations, source: :user
  has_rich_text :announcement

  normalizes :name, with: ->(v) { v.strip }
  validates :name, :starts_at, presence: true
  validates :status, inclusion: { in: STATUSES }
  validate :ends_after_start
  validate :deadline_before_start

  STATUSES.each do |s|
    define_method(:"#{s}?") { status == s }
  end

  scope :visible_to_public, -> { where(status: %w[published cancelled]) }
  scope :upcoming, -> { where('COALESCE(events.ends_at, events.starts_at) >= ?', Time.current).order(:starts_at) }
  scope :past, -> { where('COALESCE(events.ends_at, events.starts_at) < ?', Time.current).order(starts_at: :desc) }
  scope :of_type, lambda { |ids|
    ids = Array(ids).compact_blank
    where(event_type_id: ids) if ids.any?
  }
  scope :search, lambda { |q|
    where('unaccent(events.name) ILIKE unaccent(?)', "%#{sanitize_sql_like(q.strip)}%") if q.present?
  }
  scope :with_labels, lambda { |ids, match = 'any'|
    ids = Array(ids).compact_blank.map(&:to_i)
    next all if ids.empty?

    if match == 'all'
      where(id: joins(:labels).where(labels: { id: ids }).group('events.id')
                              .having('COUNT(DISTINCT labels.id) = ?', ids.size).select('events.id'))
    else
      where(id: joins(:labels).where(labels: { id: ids }).select('events.id'))
    end
  }

  # Uses the loaded association so lists can preload participations once.
  def joined_participations
    event_participations.select(&:joined?)
  end

  def past?
    (ends_at || starts_at) < Time.current
  end

  # Members and guests can sign up or cancel until the deadline (or the start, without one).
  def before_deadline?
    published? && Time.current < (registration_deadline || starts_at)
  end

  # Self-service registration also needs the self_registration flag; staff can always add people.
  def registration_open?
    self_registration? && before_deadline?
  end

  private
    def ends_after_start
      errors.add(:ends_at, :invalid) if ends_at && starts_at && ends_at < starts_at
    end

    def deadline_before_start
      errors.add(:registration_deadline, :invalid) if registration_deadline && starts_at && registration_deadline > starts_at
    end
end
