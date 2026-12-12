require 'test_helper'

class PushNotifierTest < ActiveSupport::TestCase
  include PushTestHelper

  setup do
    @user = users(:root)
    add_device(@user)
  end

  def deliver(**)
    PushNotifier.deliver(@user, kind: 'event_published', title: 'T', body: 'B', **)
  end

  test 'sends to every device' do
    with_fake_push do |sent|
      assert_equal 1, deliver
      assert_equal 'https://push.example/root', sent.first[:endpoint]
      assert_equal 'T', sent.first[:message]['title']
    end
  end

  test 'skips a kind the user switched off unless forced' do
    NotificationPreference.create!(user: @user, kind: 'event_published', enabled: false)
    with_fake_push do
      assert_equal 0, deliver
      assert_equal 1, deliver(force: true)
    end
  end

  test 'removes a device the push service reports as gone' do
    gone = WebPush::ExpiredSubscription.new(Struct.new(:code, :body).new('410', ''), 'push.example')
    with_fake_push(failure: gone) do
      assert_equal 0, deliver
    end
    assert_equal 0, @user.push_subscriptions.count
  end

  test 'raises when VAPID keys are missing' do
    assert_raises(PushNotifier::NotConfigured) { deliver }
  end

  test 'a reminder can be claimed only once' do
    assert SentNotification.claim(@user, 'deadline_reminder', 'event-1')
    assert_not SentNotification.claim(@user, 'deadline_reminder', 'event-1')
  end
end
