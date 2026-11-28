class MyEventsController < ApplicationController
  def index
    @participations = current_user.event_participations.includes(event: %i[event_type labels])
                                  .joins(:event).order('events.starts_at DESC')
  end
end
