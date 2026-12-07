class UsersController < ApplicationController
  include Pagy::Method

  load_and_authorize_resource except: %i[ create ]
  before_action :set_new_user_for_create, only: :create

  SORTS = { 'name' => 'users.name', 'login' => 'users.login', 'role' => 'users.role', 'active' => 'users.active' }.freeze

  def index
    authorize! :list, User
    @sort = SORTS.key?(params[:sort]) ? params[:sort] : 'name'
    @dir = params[:dir] == 'desc' ? 'desc' : 'asc'
    scope = @users.search(params[:q]).reorder(Arel.sql("#{SORTS.fetch(@sort)} #{@dir}"), :id)
    roles = Array(params[:role]) & User::ROLES
    scope = scope.where(role: roles) if roles.any?
    scope = scope.where(active: params[:active] == '1') if params[:active].present?
    @pagy, @users = pagy(:offset, scope, limit: page_limit)
  end

  def show
    return unless can?(:view_private, @user)
    @participations = @user.event_participations.includes(event: [ :event_type, :labels, { event_participations: :user } ])
                           .joins(:event).order('events.starts_at DESC')
    @stones = @user.event_participations.attended.count
  end

  def new
    @user.role = 'member'
  end

  def create
    authorize! :create, @user
    temporary = generate_temporary_password
    @user.password = temporary
    @user.must_change_password = true
    if @user.save
      redirect_to @user, notice: t('users.created', password: temporary)
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    @user.avatar.purge if params[:remove_avatar] == '1' && params.dig(:user, :avatar).blank?
    if @user.update(user_params)
      redirect_to @user, notice: t('users.updated')
    else
      render :edit, status: :unprocessable_content
    end
  end

  def reset_password
    authorize! :reset_password, @user
    temporary = generate_temporary_password
    @user.reset_password!(temporary)
    redirect_to @user, notice: t('users.password_reset', password: temporary)
  end

  def deactivate
    authorize! :deactivate, @user
    if @user == current_user
      redirect_to @user, alert: t('users.cannot_deactivate_self')
    else
      @user.deactivate!
      redirect_to @user, notice: t('users.deactivated')
    end
  end

  def activate
    authorize! :deactivate, @user
    @user.update!(active: true)
    redirect_to @user, notice: t('users.activated')
  end

  private
    def set_new_user_for_create
      @user = User.new(user_params)
    end

    def generate_temporary_password
      SecureRandom.alphanumeric(10)
    end

    def user_params
      allowed = [ :name, :phone, :locale, :date_format, :time_format, :theme, :avatar ]
      if can?(:manage, :all) || current_user.manager?
        allowed += %i[ login email license_number membership_number ]
        allowed << :id_number unless @user == current_user
      end
      allowed += %i[ role must_change_password ] if current_user.staff?
      allowed << :membership_started_on if current_user.root?
      permitted = params.require(:user).permit(allowed)
      raise CanCan::AccessDenied if permitted[:role] == 'root' && !current_user.root?
      permitted
    end
end
