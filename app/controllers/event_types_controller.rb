class EventTypesController < ApplicationController
  load_and_authorize_resource

  def index
    @event_types = @event_types.order(:name)
  end

  def new
  end

  def create
    if @event_type.save
      redirect_to event_types_path, notice: t('event_types.created')
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @event_type.update(event_type_params)
      redirect_to event_types_path, notice: t('event_types.updated')
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    if @event_type.destroy
      redirect_to event_types_path, notice: t('event_types.destroyed')
    else
      redirect_to event_types_path, alert: t('event_types.in_use')
    end
  end

  private
    def event_type_params
      params.require(:event_type).permit(:name)
    end
end
