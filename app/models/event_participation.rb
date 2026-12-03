class EventParticipation < ApplicationRecord
  STATUSES = %w[registered attended cancelled no_show].freeze

  belongs_to :event
  belongs_to :user
  belongs_to :stop, class_name: 'EventStop', foreign_key: :event_stop_id, optional: true

  validates :status, inclusion: { in: STATUSES }
  validates :user_id, uniqueness: { scope: :event_id }
  validates :registered_at, presence: true

  validate :stop_belongs_to_event

  before_validation { self.registered_at ||= Time.current }

  STATUSES.each do |s|
    define_method(:"#{s}?") { status == s }
  end

  scope :attended, -> { where(status: 'attended') }
  scope :joined, -> { where(status: %w[registered attended]) }

  def joined?
    registered? || attended?
  end

  def cancel!(note: nil)
    update!(status: 'cancelled', cancelled_at: Time.current, cancellation_note: note.presence)
  end

  def reregister!
    update!(status: 'registered', registered_at: Time.current, cancelled_at: nil, cancellation_note: nil)
  end

  # Keeps cancelled_at consistent when staff change the status by hand.
  def apply_status(new_status)
    return unless STATUSES.include?(new_status)

    self.status = new_status
    self.cancelled_at = new_status == 'cancelled' ? (cancelled_at || Time.current) : nil
    self.cancellation_note = nil unless new_status == 'cancelled'
  end

  private
    def stop_belongs_to_event
      errors.add(:stop, :invalid) if stop && stop.event_id != event_id
    end
end
