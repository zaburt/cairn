class PushSubscriptionsController < ApplicationController
  # Called by fetch() from push_controller.js with the browser's PushSubscription as JSON.
  def create
    subscription = PushSubscription.find_or_initialize_by(endpoint: params.require(:endpoint))
    subscription.assign_attributes(
      user: current_user,
      p256dh: params.require(:p256dh),
      auth: params.require(:auth),
      user_agent: request.user_agent.to_s[0, 255]
    )
    subscription.save!
    render json: { id: subscription.id }
  end

  def destroy
    current_user.push_subscriptions.find(params[:id]).destroy
    respond_to do |format|
      format.html { redirect_to notifications_path, notice: t('notifications.device_removed') }
      format.json { head :no_content }
    end
  end
end
