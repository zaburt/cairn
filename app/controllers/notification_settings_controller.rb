# Root-only view of every member's push devices and notification switches.
class NotificationSettingsController < ApplicationController
  before_action { authorize! :manage, :notification_settings }
  before_action :load_user, except: :index

  def index
    @users = User.active.includes(:push_subscriptions, :notification_preferences).order(:name)
                 .sort_by { |user| [ user.push_subscriptions.empty? ? 1 : 0, user.name.to_s.downcase ] }
  end

  def show
    @preferences = @user.notification_preferences.pluck(:kind, :enabled).to_h
    @devices = @user.push_subscriptions.order(:created_at)
  end

  def update
    enabled = Array(params[:kinds])
    NotificationPreference::KINDS.each do |kind|
      NotificationPreference.find_or_initialize_by(user: @user, kind: kind).update!(enabled: enabled.include?(kind))
    end
    redirect_to notification_setting_path(@user), notice: t('notification_settings.saved')
  end

  def send_test
    return redirect_to notification_setting_path(@user), alert: t('notifications.unconfigured') unless PushNotifier.configured?

    sent = PushNotifier.deliver(@user, kind: 'test', force: true, url: notifications_path,
                                       title: t('notifications.test_title'), body: t('notifications.test_body'))
    redirect_to notification_setting_path(@user), notice: t('notifications.test_sent', count: sent)
  end

  def destroy_device
    @user.push_subscriptions.find(params[:device_id]).destroy
    redirect_to notification_setting_path(@user), notice: t('notifications.device_removed')
  end

  private
    def load_user
      @user = User.find(params[:id])
    end
end
