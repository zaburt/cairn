class DuesRatesController < ApplicationController
  load_and_authorize_resource

  def index
    @dues_rates = @dues_rates.latest_first
  end

  def new
    @dues_rate.year ||= (DuesRate.maximum(:year) || (Date.current.year - 1)) + 1
  end

  def create
    if @dues_rate.save
      redirect_to dues_rates_path, notice: t('dues_rates.created')
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @dues_rate.update(dues_rate_params)
      redirect_to dues_rates_path, notice: t('dues_rates.updated')
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @dues_rate.destroy
    redirect_to dues_rates_path, notice: t('dues_rates.destroyed')
  end

  private
    def dues_rate_params
      params.require(:dues_rate).permit(:year, :amount)
    end
end
