module PushTestHelper
  # Pretends VAPID is configured and records every push instead of sending it.
  # minitest 6 no longer ships minitest/mock, so the singleton method is swapped by hand.
  def with_fake_push(failure: nil)
    vapid = Rails.application.config.x.vapid
    Rails.application.config.x.vapid = { public_key: 'pub', private_key: 'priv', subject: 'mailto:x@example.com' }
    original = WebPush.method(:payload_send)
    sent = []
    WebPush.define_singleton_method(:payload_send) do |**args|
      raise failure if failure

      sent << args.merge(message: JSON.parse(args[:message]))
    end
    yield sent
  ensure
    WebPush.define_singleton_method(:payload_send, original)
    Rails.application.config.x.vapid = vapid
  end

  def add_device(user, name = user.login)
    user.push_subscriptions.create!(endpoint: "https://push.example/#{name}", p256dh: 'p', auth: 'a')
  end
end
