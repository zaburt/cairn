class BroadcastsController < ApplicationController
  before_action { authorize! :send, :broadcasts }

  def index
    @broadcasts = Broadcast.includes(:sender).latest_first.limit(100)
  end

  def new
    @broadcast = Broadcast.new
    @users = recipients_scope
  end

  def create
    @broadcast = Broadcast.new(broadcast_params.merge(sender: current_user))
    return render_form(t('broadcasts.not_configured')) unless PushNotifier.configured?
    return render_form(@broadcast.errors.full_messages.to_sentence) unless @broadcast.save

    # A past or empty time means "now".
    if @broadcast.scheduled_for&.future?
      BroadcastJob.set(wait_until: @broadcast.scheduled_for).perform_later(@broadcast.id)
      redirect_to broadcasts_path, notice: t('broadcasts.scheduled', time: helpers.fmt_time(@broadcast.scheduled_for))
    else
      BroadcastJob.perform_later(@broadcast.id)
      redirect_to broadcasts_path, notice: t('broadcasts.queued')
    end
  end

  def cancel
    broadcast = Broadcast.find(params[:id])
    notice = broadcast.cancel! ? t('broadcasts.cancelled') : t('broadcasts.cannot_cancel')
    redirect_to broadcasts_path, notice: notice
  end

  private
    def recipients_scope = User.where(active: true).order(:name)

    def broadcast_params
      params.expect(broadcast: [ :title, :body, :url, :everyone, :scheduled_for, { user_ids: [] } ])
    end

    def render_form(error)
      @users = recipients_scope
      flash.now[:alert] = error
      render :new, status: :unprocessable_content
    end
end
