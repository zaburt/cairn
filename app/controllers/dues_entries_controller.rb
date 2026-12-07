class DuesEntriesController < ApplicationController
  before_action :set_user

  # Staff (root and managers) record debts and payments by hand.
  def create
    entry = @user.dues_entries.new(entry_params.merge(created_by: current_user))
    authorize! :create, entry
    if entry.save
      redirect_to @user, notice: t('dues_entries.created')
    else
      redirect_to @user, alert: entry.errors.full_messages.to_sentence
    end
  end

  def destroy
    entry = @user.dues_entries.find(params[:id])
    authorize! :destroy, entry
    entry.destroy
    redirect_to @user, notice: t('dues_entries.destroyed')
  end

  private
    def set_user
      @user = User.find(params[:user_id])
    end

    def entry_params
      params.require(:dues_entry).permit(:kind, :amount, :entered_on, :note)
    end
end
