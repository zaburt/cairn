class MyEventsController < ApplicationController
  def index
    @participations = current_user.event_participations.includes(event: [ :event_type, :labels, { event_participations: :user } ])
                                  .joins(:event).order('events.starts_at DESC')
  end
end
