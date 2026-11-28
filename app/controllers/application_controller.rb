class ApplicationController < ActionController::Base
  include Authentication

  allow_browser versions: :modern

  stale_when_importmap_changes

  before_action :set_locale

  rescue_from CanCan::AccessDenied do
    if authenticated?
      redirect_to root_path, alert: t('auth.not_authorized')
    else
      request_authentication
    end
  end

  PAGE_SIZES = [ 25, 50, 100 ].freeze

  helper_method :page_limit

  private
    # An explicit choice is remembered on the user and used for later lists.
    def page_limit
      requested = params[:limit].to_i
      if PAGE_SIZES.include?(requested)
        current_user.update_column(:page_size, requested) if current_user.page_size != requested
        requested
      else
        PAGE_SIZES.include?(current_user.page_size) ? current_user.page_size : 50
      end
    end

    def current_ability
      @current_ability ||= Ability.new(current_user)
    end

    def set_locale
      I18n.locale = current_user&.locale.presence || I18n.default_locale
    end
end
