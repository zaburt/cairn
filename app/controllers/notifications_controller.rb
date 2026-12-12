class NotificationsController < ApplicationController
  rate_limit to: 5, within: 1.minute, only: :send_test, with: -> { redirect_to notifications_path, alert: t('notifications.too_many') }

  def show
    @preferences = NotificationPreference.where(user: current_user).pluck(:kind, :enabled).to_h
    @devices = current_user.push_subscriptions.order(:created_at)
  end

  def update
    enabled = Array(params[:kinds])
    NotificationPreference::KINDS.each do |kind|
      preference = NotificationPreference.find_or_initialize_by(user: current_user, kind: kind)
      preference.update!(enabled: enabled.include?(kind))
    end
    redirect_to notifications_path, notice: t('notifications.saved')
  end

  # Sends a test push to all of the member's devices, ignoring their switches.
  def send_test
    return redirect_to notifications_path, alert: t('notifications.unconfigured') unless PushNotifier.configured?

    sent = PushNotifier.deliver(current_user, kind: 'test', force: true, url: notifications_path,
                                              title: t('notifications.test_title'), body: t('notifications.test_body'))
    redirect_to notifications_path, notice: t('notifications.test_sent', count: sent)
  end
end
