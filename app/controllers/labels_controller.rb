class LabelsController < ApplicationController
  load_and_authorize_resource

  def index
    @labels = @labels.order(:name)
  end

  def new
  end

  def create
    @label.user = current_user
    if @label.save
      redirect_to labels_path, notice: t('labels.created')
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @label.update(label_params)
      redirect_to labels_path, notice: t('labels.updated')
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @label.destroy
    redirect_to labels_path, notice: t('labels.destroyed')
  end

  private
    def label_params
      params.require(:label).permit(:name, :color, :background_color)
    end
end
