class SentNotification < ApplicationRecord
  belongs_to :user

  validates :kind, :subject, presence: true

  # Returns true only for the first caller, so a reminder is never sent twice.
  def self.claim(user, kind, subject)
    create!(user: user, kind: kind, subject: subject)
    true
  rescue ActiveRecord::RecordNotUnique
    false
  end
end
