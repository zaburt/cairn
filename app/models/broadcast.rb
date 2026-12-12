# An admin-written push message: sent at once or at a chosen time, kept as history.
class Broadcast < ApplicationRecord
  STATUSES = %w[scheduled sent cancelled].freeze
  MAX_TITLE = 60
  MAX_BODY = 200

  belongs_to :sender, class_name: 'User'

  normalizes :title, :body, with: ->(v) { v.strip }
  normalizes :url, with: ->(v) { v.strip.presence || '/' }
  validates :title, presence: true, length: { maximum: MAX_TITLE }
  validates :body, presence: true, length: { maximum: MAX_BODY }
  validates :status, inclusion: { in: STATUSES }
  validate :url_stays_in_app
  validate :recipients_present
  validate :scheduled_in_the_future, on: :create

  STATUSES.each do |s|
    define_method(:"#{s}?") { status == s }
  end

  scope :latest_first, -> { order(Arel.sql('COALESCE(broadcasts.scheduled_for, broadcasts.created_at) DESC')) }

  before_validation { self.user_ids = Array(user_ids).compact_blank.map(&:to_i).uniq }

  # Only paths inside the app: a pushed link must never lead to another site.
  def self.safe_url?(url)
    url.start_with?('/') && !url.start_with?('//') && !url.include?('\\')
  end

  def recipients
    scope = User.where(active: true)
    everyone? ? scope : scope.where(id: user_ids)
  end

  def cancel! # rubocop:disable Naming/PredicateMethod
    self.class.where(id: id, status: 'scheduled').update_all(status: 'cancelled', updated_at: Time.current) == 1
  end

  # Sends the message exactly as written to every device of each recipient, ignoring their switches.
  # Claims the row first so two runs can never send twice.
  def deliver! # rubocop:disable Naming/PredicateMethod
    return false unless self.class.where(id: id, status: 'scheduled').update_all(status: 'sent', sent_at: Time.current) == 1

    members = recipients.to_a
    devices = 0
    members.each do |user|
      devices += PushNotifier.deliver(user, kind: 'broadcast', title: title, body: body, url: url, force: true)
    end
    update_columns(recipient_count: members.size, device_count: devices)
    true
  end

  private
    def url_stays_in_app
      errors.add(:url, :invalid) unless Broadcast.safe_url?(url.to_s)
    end

    def recipients_present
      errors.add(:user_ids, :blank) if !everyone? && user_ids.empty?
    end

    def scheduled_in_the_future
      errors.add(:scheduled_for, :invalid) if scheduled_for && scheduled_for < 1.minute.ago
    end
end
