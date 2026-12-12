class NotificationPreference < ApplicationRecord
  KINDS = %w[event_published event_changed event_cancelled deadline_reminder dues_reminder].freeze

  belongs_to :user

  validates :kind, inclusion: { in: KINDS }, uniqueness: { scope: :user_id }

  def self.enabled?(user, kind)
    where(user: user, kind: kind).pick(:enabled) != false
  end
end
