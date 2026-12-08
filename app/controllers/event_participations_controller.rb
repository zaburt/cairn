class EventParticipationsController < ApplicationController
  before_action :set_event, only: %i[ create person candidates bulk ]
  before_action :set_participation, only: %i[ update cancel stop ]

  PERSON_ATTRIBUTES = %i[name login email phone id_number license_number membership_number membership_started_on
                         role locale date_format time_format theme].freeze

  # Members and guests register themselves while registration is open;
  # managers and root users can add any active user at any time.
  def create
    user = target_user
    participation = @event.event_participations.find_or_initialize_by(user: user)
    authorize! :create, participation
    return redirect_to @event, alert: t('participations.closed') unless staff? || @event.registration_open?

    stop = @event.event_stops.find_by(id: params[:stop_id])
    return redirect_to @event, alert: t('participations.stop_required') if stop.nil? && @event.event_stops.any? && !staff?

    participation.stop = stop
    if participation.new_record?
      participation.save!
    elsif participation.cancelled?
      participation.reregister!
    else
      return redirect_to @event, alert: t('participations.already')
    end
    redirect_to @event, notice: t('participations.registered')
  end

  def update
    authorize! :update, @participation
    @participation.apply_status(params.dig(:event_participation, :status)) if params.dig(:event_participation, :status).present?
    @participation.assign_attributes(params.require(:event_participation).permit(:notes, :cancellation_note, :event_stop_id))
    @participation.save!
    # Inline edits from a row's Turbo Frame update in place, so no flash message is left behind.
    if request.headers['Turbo-Frame'].present?
      redirect_to @participation.event
    else
      redirect_to @participation.event, notice: t('participations.updated')
    end
  end

  # Members change their own boarding stop until the deadline; staff can always.
  def stop
    authorize! :cancel, @participation
    event = @participation.event
    return redirect_to event, alert: t('participations.closed') unless staff? || event.before_deadline?

    stop = event.event_stops.find_by(id: params[:stop_id])
    return redirect_to event, alert: t('participations.stop_required') if stop.nil? && event.event_stops.any? && !staff?

    @participation.update!(stop: stop)
    redirect_to event, notice: t('participations.updated')
  end

  # Staff only: creates someone who has no record yet (a guest who cannot sign in until a
  # password is set) and registers them for the event.
  def person
    authorize! :update, EventParticipation
    attrs = params.require(:person).permit(*PERSON_ATTRIBUTES, :password).to_h.transform_values(&:presence).compact
    password = attrs.delete('password')
    user = User.new({ 'role' => 'guest', 'locale' => current_user.locale }.merge(attrs))
    user.login ||= User.unique_login_for(user.name) if user.name.present?
    user.password = password || SecureRandom.base64(24)
    user.must_change_password = true
    authorize! :create, user
    saved = User.transaction do
      user.save && @event.event_participations.create!(user: user, stop: @event.event_stops.find_by(id: params[:stop_id]))
    end
    if saved
      redirect_to @event, notice: t('participations.person_added', name: user.name)
    else
      redirect_to @event, alert: user.errors.full_messages.to_sentence
    end
  end

  # Staff only: active users not yet on the event matching the typed text.
  def candidates
    authorize! :update, EventParticipation
    @query = params[:q].to_s.strip
    @candidates = if @query.empty?
                    User.none
                  else
                    User.active.where.not(id: @event.event_participations.select(:user_id)).search(@query).order(:name).limit(8)
                  end
  end

  def bulk
    authorize! :update, EventParticipation
    status = params[:status]
    return redirect_to @event, alert: t('participations.bulk_invalid') unless EventParticipation::STATUSES.include?(status)

    rows = @event.event_participations.where(id: Array(params[:ids]))
    EventParticipation.transaction do
      rows.each do |participation|
        participation.apply_status(status)
        participation.save!
      end
    end
    redirect_to @event, notice: t('participations.bulk_updated', count: rows.size)
  end

  def cancel
    authorize! :cancel, @participation
    return redirect_to @participation.event, alert: t('participations.closed') unless staff? || @participation.event.before_deadline?

    @participation.cancel!(note: params[:cancellation_note])
    redirect_to @participation.event, notice: t('participations.cancelled')
  end

  private
    def staff? = current_user.staff?

    def set_event
      @event = Event.accessible_by(current_ability).find(params[:event_id])
    end

    def set_participation
      @participation = EventParticipation.find(params[:id])
    end

    def target_user
      return current_user unless staff? && params[:user_id].present?
      User.active.find(params[:user_id])
    end
end
