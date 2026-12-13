require 'web-push'

# Sends one Web Push message to every device of a user.
# Returns the number of devices that accepted it.
class PushNotifier
  class NotConfigured < StandardError; end

  def self.configured?
    config = Rails.application.config.x.vapid
    config[:public_key].present? && config[:private_key].present?
  end

  # force: true skips the user's notification preferences (used by the test rake task).
  def self.deliver(user, kind:, title:, body:, url: '/', force: false)
    raise NotConfigured, 'VAPID_PUBLIC_KEY and VAPID_PRIVATE_KEY are not set' unless configured?
    return 0 unless force || NotificationPreference.enabled?(user, kind)

    payload = { title: title, body: body, url: url }.to_json
    user.push_subscriptions.count { |subscription| send_to(subscription, payload) }
  end

  # Sends to one chosen device, whatever the owner's switches say. Returns true when the push service accepted it.
  def self.deliver_to_device(subscription, title:, body:, url: '/')
    raise NotConfigured, 'VAPID_PUBLIC_KEY and VAPID_PRIVATE_KEY are not set' unless configured?

    send_to(subscription, { title: title, body: body, url: url }.to_json)
  end

  def self.send_to(subscription, payload)
    config = Rails.application.config.x.vapid
    WebPush.payload_send(
      message: payload,
      endpoint: subscription.endpoint,
      p256dh: subscription.p256dh,
      auth: subscription.auth,
      vapid: { subject: config[:subject], public_key: config[:public_key], private_key: config[:private_key] },
      ttl: 24 * 60 * 60,
      # The gem defaults to normal, which Android defers while the phone is dozing.
      urgency: 'high'
    )
    subscription.update_columns(last_used_at: Time.current)
    true
  rescue WebPush::ExpiredSubscription, WebPush::InvalidSubscription
    # The push service says this device is gone; stop sending to it.
    subscription.destroy
    false
  rescue WebPush::ResponseError => e
    # Includes Unauthorized: a wrong VAPID key must not delete every device.
    Rails.logger.warn("Push to subscription #{subscription.id} failed: #{e.message}")
    false
  end
  private_class_method :send_to
end
