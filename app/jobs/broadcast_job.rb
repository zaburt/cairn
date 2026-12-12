class BroadcastJob < ApplicationJob
  queue_as :default

  def perform(broadcast_id)
    broadcast = Broadcast.find_by(id: broadcast_id)
    broadcast.deliver! if broadcast&.scheduled? && PushNotifier.configured?
  end
end
