class EventsController < ApplicationController
  include Pagy::Method

  load_and_authorize_resource

  def index
    scope = @events.includes(:event_type, :labels, event_participations: :user)
    @tab = params[:tab] == 'past' ? 'past' : 'upcoming'
    scope = @tab == 'past' ? scope.past : scope.upcoming
    @tab_total = scope.count
    scope = scope.of_type(params[:event_type_id]).search(params[:q]).with_labels(params[:label_ids], params[:match])
    statuses = Array(params[:status]) & Event::STATUSES
    scope = scope.where(status: statuses) if statuses.any?
    @pagy, @events = pagy(:offset, scope, limit: page_limit)
    @event_types = EventType.order(:name)
    @labels = Label.order(:name)
  end

  def show
  end

  def new
    @event.starts_at ||= 1.week.from_now.change(hour: 9, min: 0)
  end

  def create
    @event.created_by = current_user
    if @event.save
      redirect_to @event, notice: t('events.created')
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @event.update(event_params)
      redirect_to @event, notice: t('events.updated')
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @event.destroy
    redirect_to events_path, notice: t('events.destroyed')
  end

  private
    def event_params
      params.require(:event).permit(:name, :starts_at, :ends_at, :event_type_id, :status,
                                    :registration_deadline, :distance, :self_registration, :announcement, label_ids: [], stop_ids: [], leader_ids: [])
    end
end
