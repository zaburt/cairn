class NotificationsController < ApplicationController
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
end
