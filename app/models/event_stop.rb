class EventStop < ApplicationRecord
  belongs_to :event
  belongs_to :stop
  has_many :event_participations, dependent: :nullify

  delegate :name, to: :stop

  after_commit :queue_change_notification, on: %i[create destroy]

  private
    def queue_change_notification
      EventNotificationJob.set(wait: Event::CHANGE_DELAY).perform_later(event_id, 'event_changed', 'stops')
    end
end
