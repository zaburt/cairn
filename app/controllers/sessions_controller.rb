class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[ new create ]
  skip_before_action :require_password_change, only: :destroy

  def new
  end

  def create
    if (user = User.authenticate_login(params[:login], params[:password]))
      start_new_session_for user, remember: params[:remember_me] == '1'
      redirect_to after_authentication_url
    else
      redirect_to new_session_path(login: params[:login]), alert: t('auth.invalid_login')
    end
  end

  def destroy
    terminate_session
    redirect_to new_session_path, status: :see_other
  end
end
