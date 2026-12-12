class EventNotificationJob < ApplicationJob
  queue_as :default

  # kind: event_published, event_cancelled or event_changed; what: 'time' or 'stops' (event_changed only)
  def perform(event_id, kind, what = nil)
    event = Event.find_by(id: event_id)
    return unless event && PushNotifier.configured? && relevant?(event, kind, what)

    subject = subject_for(event, kind, what)
    recipients(event, kind).find_each do |user|
      next unless SentNotification.claim(user, kind, subject)

      I18n.with_locale(user.locale) do
        PushNotifier.deliver(user, kind: kind, url: "/events/#{event.id}", **message(event, user, kind, what))
      end
    end
  end

  private
    # The state may have moved on while the job waited in the queue.
    # Past events (e.g. imported history) never notify anyone.
    def relevant?(event, kind, what)
      return false if event.past?

      case kind
      when 'event_published' then event.published?
      when 'event_cancelled' then event.cancelled?
      when 'event_changed'
        # A brand new event is announced by event_published; its stops are not a "change".
        event.published? && !(what == 'stops' && event.created_at > 5.minutes.ago)
      else false
      end
    end

    # Changes are keyed by the current state so repeated saves of the same state notify once.
    def subject_for(event, kind, what)
      return event.id.to_s unless kind == 'event_changed'

      state = [ event.starts_at.to_i, event.event_stops.pluck(:stop_id).sort ].join('-')
      "#{event.id}:#{what}:#{Digest::SHA1.hexdigest(state)[0, 8]}"
    end

    def recipients(event, kind)
      active = User.where(active: true, id: PushSubscription.select(:user_id))
      return active if kind == 'event_published'

      active.where(id: event.event_participations.joined.select(:user_id))
    end

    def message(event, user, kind, what)
      key = kind == 'event_changed' ? "push.event_changed_#{what}" : "push.#{kind}"
      { title: I18n.t("#{key}.title"),
        body: I18n.t("#{key}.body", name: event.name, time: user.format_time(event.starts_at)) }
    end
end
