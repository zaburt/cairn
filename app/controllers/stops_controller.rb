class StopsController < ApplicationController
  load_and_authorize_resource

  def index
    @stops = @stops.order(:name)
  end

  def new
  end

  def create
    if @stop.save
      redirect_to stops_path, notice: t('stops.created')
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @stop.update(stop_params)
      redirect_to stops_path, notice: t('stops.updated')
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    if @stop.destroy
      redirect_to stops_path, notice: t('stops.destroyed')
    else
      redirect_to stops_path, alert: t('stops.in_use')
    end
  end

  private
    def stop_params
      params.require(:stop).permit(:name)
    end
end
