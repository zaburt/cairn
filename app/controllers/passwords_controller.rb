class PasswordsController < ApplicationController
  skip_before_action :require_password_change

  def edit
  end

  def update
    user = current_user
    if !user.authenticate(params[:current_password].to_s)
      flash.now[:alert] = t('auth.wrong_current_password')
      render :edit, status: :unprocessable_content
    elsif params[:password].to_s == params[:current_password].to_s
      flash.now[:alert] = t('auth.password_must_differ')
      render :edit, status: :unprocessable_content
    elsif user.update(password: params[:password], password_confirmation: params[:password_confirmation],
                      must_change_password: false)
      user.sessions.where.not(id: Current.session.id).destroy_all
      redirect_to root_path, notice: t('auth.password_changed')
    else
      flash.now[:alert] = user.errors.full_messages.to_sentence
      render :edit, status: :unprocessable_content
    end
  end
end
