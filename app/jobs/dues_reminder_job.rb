class DuesReminderJob < ApplicationJob
  queue_as :default

  # Runs monthly: members with an open balance get one reminder per month, with the amount.
  def perform
    return unless PushNotifier.configured?

    month = Date.current.strftime('%Y-%m')
    users = User.where(active: true, id: PushSubscription.select(:user_id)).to_a
    summaries = DuesSummary.for(users)
    users.each do |user|
      balance = summaries.fetch(user.id).balance
      next unless balance.positive? && SentNotification.claim(user, 'dues_reminder', month)

      I18n.with_locale(user.locale) do
        amount = "#{ActiveSupport::NumberHelper.number_to_rounded(balance, precision: 2)} TL"
        PushNotifier.deliver(user, kind: 'dues_reminder', url: "/users/#{user.id}",
                                   title: I18n.t('push.dues_reminder.title'),
                                   body: I18n.t('push.dues_reminder.body', amount: amount))
      end
    end
  end
end
