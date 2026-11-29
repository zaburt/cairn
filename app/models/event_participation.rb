class EventParticipation < ApplicationRecord
  STATUSES = %w[registered attended cancelled no_show].freeze

  belongs_to :event
  belongs_to :user

  validates :status, inclusion: { in: STATUSES }
  validates :user_id, uniqueness: { scope: :event_id }
  validates :registered_at, presence: true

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
end
