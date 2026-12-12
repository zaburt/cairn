class DeadlineReminderJob < ApplicationJob
  queue_as :default

  # Runs daily at 10:00: events whose registration closes in 2 days. Members who already joined are skipped.
  def perform
    return unless PushNotifier.configured?

    day = Date.current + 2
    events = Event.where(status: 'published', self_registration: true, registration_deadline: day.in_time_zone.all_day)
    events.find_each do |event|
      joined = event.event_participations.joined.select(:user_id)
      users = User.where(active: true, id: PushSubscription.select(:user_id)).where.not(id: joined)
      users.find_each { |user| remind(user, event) }
    end
  end

  private
    def remind(user, event)
      return unless SentNotification.claim(user, 'deadline_reminder', event.id.to_s)

      I18n.with_locale(user.locale) do
        PushNotifier.deliver(
          user, kind: 'deadline_reminder', url: "/events/#{event.id}",
                title: I18n.t('push.deadline_reminder.title'),
                body: I18n.t('push.deadline_reminder.body', name: event.name,
                                                            deadline: user.format_time(event.registration_deadline))
        )
      end
    end
end
